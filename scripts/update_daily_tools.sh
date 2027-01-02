#!/bin/bash
# Moves the daily tools to their newest versions and writes new checksums.
# Needs mise. Set GITHUB_TOKEN to avoid the GitHub rate limit.
set -euo pipefail

cd "$(dirname "$0")/.."
export MISE_SYSTEM_CONFIG_DIR="$PWD/daily-tools"
# Keep your own mise settings out of it
MISE_CONFIG_DIR=$(mktemp -d)
MISE_DATA_DIR=$(mktemp -d)
export MISE_CONFIG_DIR MISE_DATA_DIR MISE_YES=1
trap 'rm -rf "$MISE_CONFIG_DIR" "$MISE_DATA_DIR"' EXIT

cd "$MISE_CONFIG_DIR"
# A week of waiting gives others time to find a bad or hacked release
mise upgrade --bump --minimum-release-age 7d
mise lock --global --platform linux-x64,linux-arm64
