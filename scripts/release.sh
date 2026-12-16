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
config=Config/Version.xcconfig
current=$(awk '$1 == "CURRENT_PROJECT_VERSION" {print $3}' "$config")
[[ $current =~ ^[0-9]+$ ]] || fail 'Invalid Xcode build number.'
build=$((current + 1))
VERSION="$version" BUILD_NUMBER="$build" REQUIRE_DMG=1 ./build.sh

contents="Fan Control.app/Contents"
[[ $(plutil -extract CFBundleShortVersionString raw "$contents/Info.plist") == "$version" ]] || fail 'Unexpected app version.'
[[ $(plutil -extract CFBundleVersion raw "$contents/Info.plist") == "$build" ]] || fail 'Unexpected build number.'
[[ -s "$contents/Resources/AppIcon.icns" ]] || fail 'Missing app icon.'
for language in en fr de es ko zh-Hans; do
    [[ -s "$contents/Resources/$language.lproj/Localizable.strings" ]] || fail "Missing localization: $language"
done
for executable in FanControl smc-helper; do
    architectures=" $(lipo -archs "$contents/MacOS/$executable") "
    [[ $architectures == *" arm64 "* && $architectures == *" x86_64 "* ]] || fail "Incomplete universal binary: $executable"
done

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

sed -i '' -E "s/^MARKETING_VERSION = .*/MARKETING_VERSION = $version/; s/^CURRENT_PROJECT_VERSION = .*/CURRENT_PROJECT_VERSION = $build/" "$config"
git commit -m "Release $version" -- "$config"
git_github push --atomic "https://github.com/$repository.git" main "HEAD:refs/tags/v$version"
gh release create "v$version" Fan.Control.dmg --repo "$repository" --title "v$version" --generate-notes --verify-tag
