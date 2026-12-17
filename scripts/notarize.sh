#!/bin/bash
# Developer ID distribution outside the Mac App Store. Never publishes a release.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to a notarytool keychain profile}"
export REQUIRE_DMG=1
./build.sh
codesign --verify --deep --strict Fanner.app
xcrun stapler validate Fanner.app
xcrun stapler validate Fanner.dmg
spctl --assess --type execute --verbose Fanner.app
