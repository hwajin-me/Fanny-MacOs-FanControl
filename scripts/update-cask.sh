#!/bin/bash
# Usage: scripts/update-cask.sh VERSION SHA256
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# -eq 2 && $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $2 =~ ^[0-9a-f]{64}$ ]] || {
    echo 'Usage: scripts/update-cask.sh MAJOR.MINOR.PATCH SHA256' >&2
    exit 2
}
sed -i '' -E -e "s/^  version .*/  version \"$1\"/" -e "s/^  sha256 .*/  sha256 \"$2\"/" Casks/fanny-fan-control.rb
