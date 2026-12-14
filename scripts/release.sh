#!/bin/bash
# Builds, signs, notarizes and publishes a version from this Mac. GitHub Actions then
# updates the Homebrew cask. See docs/RELEASING.md.
#   scripts/release.sh 2.1.0 [--dry-run]
set -euo pipefail
cd "$(dirname "$0")/.."

repository=hwajin-me/Fanny-MacOs-FanControl
version="${1:-}"
export NOTARY_PROFILE="${NOTARY_PROFILE:-open-caffeine-notary}"

fail() { echo "Error: $*" >&2; exit 1; }
# Uses the login of `gh`, which also works on networks that block SSH.
git_github() { git -c credential.helper= -c credential.helper='!gh auth git-credential' "$@"; }

[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $# -le 2 && ${2:---dry-run} == --dry-run ]] || fail 'Usage: scripts/release.sh MAJOR.MINOR.PATCH [--dry-run]'
xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" ${NOTARY_KEYCHAIN:+--keychain "$NOTARY_KEYCHAIN"} > /dev/null \
    || fail "The notary profile $NOTARY_PROFILE does not work. Set NOTARY_PROFILE to another one."
if [[ ${2:-} != --dry-run ]]; then
    [[ -z $(git status --porcelain) && $(git branch --show-current) == main ]] || fail 'Release from a clean main branch.'
    git_github fetch -q "https://github.com/$repository.git" main
    [[ $(git rev-list --count HEAD..FETCH_HEAD) == 0 ]] || fail 'Pull first: GitHub has newer commits.'
    ! gh release view "v$version" --repo "$repository" > /dev/null 2>&1 || fail "v$version is already published."
fi

scripts/test.sh
VERSION="$version" REQUIRE_DMG=1 ./build.sh

codesign --verify --deep --strict 'Fan Control.app'
xcrun stapler validate 'Fan Control.app'
xcrun stapler validate 'Fan Control.dmg'
spctl --assess --type execute --verbose 'Fan Control.app'
# The name that the cask and earlier releases use.
cp 'Fan Control.dmg' Fan.Control.dmg
if [[ ${2:-} == --dry-run ]]; then
    echo "Fan.Control.dmg is ready. Nothing was published."
    exit 0
fi

sed -i '' -E "s/^VERSION_DEFAULT=.*/VERSION_DEFAULT=\"$version\"/" build.sh
git diff --quiet || git commit -am "Release $version"
git_github push --atomic "https://github.com/$repository.git" main "HEAD:refs/tags/v$version"
gh release create "v$version" Fan.Control.dmg --repo "$repository" --title "v$version" --generate-notes --verify-tag
