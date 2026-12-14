#!/bin/bash
# Starts a release: records the version, then commits, tags and pushes. GitHub Actions
# builds, signs, notarizes and publishes it. See docs/RELEASING.md.
set -euo pipefail
cd "$(dirname "$0")/.."

repository=hwajin-me/Fanny-MacOs-FanControl
version="${1:-}"
if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo 'Usage: scripts/release.sh MAJOR.MINOR.PATCH' >&2
    exit 2
fi
if [[ -n $(git status --porcelain) || $(git branch --show-current) != main ]]; then
    echo 'Release from a clean main branch.' >&2
    exit 1
fi
configured="$(gh secret list --repo "$repository" --json name -q '.[].name')"
for name in DEVELOPER_ID_P12_BASE64 DEVELOPER_ID_P12_PASSWORD NOTARY_KEY_BASE64 NOTARY_KEY_ID NOTARY_ISSUER_ID; do
    grep -qx "$name" <<< "$configured" || { echo "Missing secret $name. Run scripts/setup-release-secrets.sh first." >&2; exit 1; }
done

scripts/test.sh
sed -i '' -E "s/^VERSION_DEFAULT=.*/VERSION_DEFAULT=\"$version\"/" build.sh
git diff --quiet || git commit -am "Release $version"
git tag "v$version"
git push --atomic origin main "refs/tags/v$version"
echo "Started: https://github.com/$repository/actions/workflows/release.yml"
