#!/bin/bash
# Installs the daily tools in a container and runs each of them.
# Usage: scripts/test_daily_tools.sh <image>
set -euo pipefail

docker run --rm -e GITHUB_TOKEN -i "$1" bash -euo pipefail <<'SCRIPT'
mise install >/tmp/out 2>&1 || { cat /tmp/out; exit 1; }

# Command and the argument that prints its version
checks=(
  "actionlint --version" "age --version" "ansible-lint --version"
  "argocd version --client" "azcopy --version" "gitleaks version"
  "k6 version" "k9s version" "kubeconform -v" "kubectx --help" "kubens --help"
  "pre-commit --version" "sops --version" "sqlcmd --version" "stern --version"
  "terraform-docs --version" "tflint --version" "tofu version" "trivy --version"
  "uv --version"
)
for check in "${checks[@]}"; do
  # shellcheck disable=SC2086
  $check >/tmp/out 2>&1 || { echo "[Error] $check"; cat /tmp/out; exit 1; }
  echo "[OK] $check"
done
SCRIPT
