#!/bin/bash

# Exit immediately if any command fails.
set -euo pipefail

cd "$(dirname "$0")"
APP_NAME="Fanner"
APP_EXECUTABLE="Fanner"
HELPER_EXECUTABLE="smc-helper"
if [[ -z ${SIGNING_IDENTITY:-} ]]; then
    SIGNING_IDENTITY="$(security find-identity -v -p codesigning | awk '/"Developer ID Application:/ && !found { print $2; found=1 }')" || SIGNING_IDENTITY=""
fi
if [[ -n ${NOTARY_PROFILE:-} && ${SIGNING_IDENTITY:--} == - ]]; then
    echo 'A Developer ID Application signing identity is required for notarization.' >&2
    exit 1
fi
sign_args=(--force --sign "${SIGNING_IDENTITY:--}")
if [[ ${SIGNING_IDENTITY:--} == - ]]; then
    echo 'Warning: using an ad hoc signature; this build cannot be released.' >&2
else
    sign_args+=(--timestamp)
fi

# Submits a file to Apple and waits for the result. Set NOTARY_PROFILE to the name of a
# profile saved with `notarytool store-credentials`, and NOTARY_KEYCHAIN if it is not in
# the login keychain.
notarize() {
    local options=(--keychain-profile "$NOTARY_PROFILE" --wait)
    if [[ -n ${NOTARY_KEYCHAIN:-} ]]; then options+=(--keychain "$NOTARY_KEYCHAIN"); fi
    local result="$PRODUCTS_DIR/notary-$(basename "$1").plist"
    xcrun notarytool submit "$1" "${options[@]}" --output-format plist > "$result"
    if [[ $(plutil -extract status raw "$result") != Accepted ]]; then
        echo "Notarization failed. See $result for the submission ID." >&2
        return 1
    fi
}

APP_DIR="${APP_NAME}.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"

PRODUCTS_DIR="${BUILD_DIR:-.build}/products"
ARCHIVE="$PRODUCTS_DIR/Fanner.xcarchive"
mkdir -p "$PRODUCTS_DIR"
settings=("ARCHS=${ARCHS:-arm64 x86_64}" ONLY_ACTIVE_ARCH=NO)
if [[ -n ${VERSION:-} ]]; then settings+=("MARKETING_VERSION=$VERSION"); fi
if [[ -n ${BUILD_NUMBER:-} ]]; then settings+=("CURRENT_PROJECT_VERSION=$BUILD_NUMBER"); fi
if [[ -n ${MACOS_DEPLOYMENT_TARGET:-} ]]; then
    settings+=("MACOSX_DEPLOYMENT_TARGET=$MACOS_DEPLOYMENT_TARGET")
fi

# Archive with local signing. Apply the distribution identity only to the exported copy.
xcodebuild -project Fanner.xcodeproj -scheme Fanner -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath .build/Xcode \
    -archivePath "$ARCHIVE" "${settings[@]}" archive
product="$ARCHIVE/Products/Applications/$APP_DIR"
VERSION="$(plutil -extract CFBundleShortVersionString raw "$product/Contents/Info.plist")"
test -x "$product/Contents/MacOS/$HELPER_EXECUTABLE"
rm -rf "$APP_DIR"
ditto "$product" "$APP_DIR"

echo "$APP_EXECUTABLE architectures: $(lipo -archs "$MACOS_DIR/$APP_EXECUTABLE")"
echo "$HELPER_EXECUTABLE architectures: $(lipo -archs "$MACOS_DIR/$HELPER_EXECUTABLE")"
echo "$APP_EXECUTABLE deployment targets:"
vtool -show-build "$MACOS_DIR/$APP_EXECUTABLE" | grep "minos"
echo "$HELPER_EXECUTABLE deployment targets:"
vtool -show-build "$MACOS_DIR/$HELPER_EXECUTABLE" | grep "minos"

# 7. Codesign app bundle and binaries
echo "Codesigning app and binaries..."
codesign "${sign_args[@]}" --options runtime "$MACOS_DIR/$HELPER_EXECUTABLE"
codesign "${sign_args[@]}" --options runtime "$MACOS_DIR/$APP_EXECUTABLE"
codesign "${sign_args[@]}" --options runtime "$APP_DIR"

if [[ -n ${NOTARY_PROFILE:-} ]]; then
    # The app gets its own ticket, so that a copy taken out of the DMG also opens offline.
    echo "Notarizing app..."
    ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$PRODUCTS_DIR/notarize.zip"
    codesign --verify --deep --strict "$APP_DIR"
    notarize "$PRODUCTS_DIR/notarize.zip"
    xcrun stapler staple "$APP_DIR"
fi

# 8. Create a drag-and-drop DMG when possible. Some managed, sandboxed, or
# headless environments cannot provide the device service required by hdiutil;
# in that case, preserve the signed app in a Finder-installable ZIP instead.
echo "Packaging to DMG..."
rm -f "Fanner.dmg"
rm -f "Fanner.zip"
rm -rf dist
mkdir -p dist
cp -R "$APP_DIR" dist/
# Add a symbolic link to /Applications for easy drag-and-drop installation
ln -s /Applications dist/Applications

if hdiutil create -volname "Fanner v$VERSION" -srcfolder dist -ov -format UDZO "Fanner.dmg"; then
    rm -rf dist
    echo "Codesigning DMG..."
    codesign "${sign_args[@]}" "Fanner.dmg"
    if [[ -n ${NOTARY_PROFILE:-} ]]; then
        notarize "Fanner.dmg"
        xcrun stapler staple "Fanner.dmg"
    fi
    echo "=== Build and Packaging Complete: 'Fanner.dmg' created successfully ==="
else
    rm -f "Fanner.dmg"
    rm -rf dist

    if [[ -n ${REQUIRE_DMG:-} ]]; then
        echo "Error: DMG packaging failed." >&2
        exit 1
    fi
    echo "Warning: DMG packaging failed; creating a ZIP fallback..."
    ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "Fanner.zip"
    echo "=== Build and Packaging Complete: 'Fanner.zip' created successfully ==="
fi
