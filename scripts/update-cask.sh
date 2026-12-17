#!/bin/bash
# Usage: scripts/update-cask.sh VERSION SHA256
# Install: brew tap hwajin-me/fanner && brew install --cask fanner
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# -eq 2 && $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $2 =~ ^[0-9a-f]{64}$ ]] || {
    echo 'Usage: scripts/update-cask.sh MAJOR.MINOR.PATCH SHA256' >&2
    exit 2
}
# A previous release may still be waiting for a runner when a new one ships.
current=$(awk '/^  version / { gsub(/"/, "", $2); print $2; exit }' Casks/fanner.rb)
if [[ "$current" != "$1" && $(printf '%s\n' "$current" "$1" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1) == "$current" ]]; then
    echo "Skipping older cask $1 (already at $current)."
    exit 0
fi
sed -i '' -E -e "s/^  version .*/  version \"$1\"/" -e "s/^  sha256 .*/  sha256 \"$2\"/" \
    Casks/fanner.rb
