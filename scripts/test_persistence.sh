#!/bin/bash
# Checks that settings and history survive a restart, a crash and a new container.
# Usage: scripts/test_persistence.sh <image>
set -euo pipefail

image=$1
name="toolkit-persistence-$$"
state=$(mktemp -d)
ssh_mount=$(mktemp -d)

cleanup() {
  docker rm -f "$name" >/dev/null 2>&1 || true
  # Files in the folders belong to root, so remove them from a container
  docker run --rm -v "$state:/a" -v "$ssh_mount:/b" --entrypoint find "$image" /a /b -mindepth 1 -delete || true
  rmdir "$state" "$ssh_mount"
}
trap cleanup EXIT

start() {
  docker run -d --name "$name" --init -v "$state:/dtc" -v "$ssh_mount:/root/.ssh" "$image" sleep infinity >/dev/null
  wait_until_ready
}

# The start script ends by becoming "sleep infinity"
wait_until_ready() {
  for _ in $(seq 60); do
    docker top "$name" -eo pid,args 2>/dev/null | grep -Eq '^ *[0-9]+ +sleep infinity' && return
    sleep 0.5
  done
  echo "[Error] the container did not start"
  exit 1
}

run() { docker exec "$name" "$@"; }

expect() {
  local what=$1 wanted=$2 got
  shift 2
  got=$(run "$@" 2>&1) || true
  if [[ $got != *"$wanted"* ]]; then
    echo "[Error] $what: expected '$wanted' but found '$got'"
    exit 1
  fi
  echo "[OK] $what"
}

check_saved() {
  echo "-- $1"
  expect "Git name" "Toolkit Test" git config --global user.name
  expect "AWS region" "eu-west-1" aws configure get region
  expect "Azure CLI setting" "table" az config get core.output --query value -o tsv
  expect "GitHub CLI setting" "nano" gh config get editor
  expect "Google Cloud setting" "toolkit-test" gcloud config get-value project
  expect "Kubernetes cluster" "test-cluster" kubectl config get-clusters
  expect "Shell history" "echo saved-by-history" cat /root/.bash_history
  expect "Own SSH mount wins" "from-host" cat /root/.ssh/marker
  expect "No links inside the saved folders" "0" sh -c 'find /dtc -maxdepth 3 -lname "/dtc/*" | wc -l'
}

# A loop that versions up to 0.11.0 left behind after a restart
mkdir "$state/.aws" && ln -s /dtc/.aws "$state/.aws/.aws"
echo from-host > "$ssh_mount/marker"

start
run git config --global user.name "Toolkit Test"
run aws configure set region eu-west-1
run az config set core.output=table 2>/dev/null
run gh config set editor nano
run gcloud config set project toolkit-test --quiet 2>/dev/null
run kubectl config set-cluster test-cluster --server=https://127.0.0.1:6443 >/dev/null
# An interactive shell that never exits cleanly, like a closed terminal
(echo "echo saved-by-history"; sleep 8) | docker exec -i "$name" bash -i >/dev/null 2>&1 &
sleep 5
check_saved "first start"

docker restart -t 1 "$name" >/dev/null
wait_until_ready
check_saved "after a restart"

docker kill "$name" >/dev/null
docker rm "$name" >/dev/null
start
check_saved "after a crash, in a new container"
wait || true

echo "-- without a saved folder"
docker run --rm "$image" git --version 2>/dev/null
echo "Everything was saved."
