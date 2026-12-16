#!/bin/bash

# Exit immediately if any command fails.
set -euo pipefail

# Set by scripts/release.sh.
VERSION_DEFAULT="2.3.10"
VERSION="${VERSION:-$VERSION_DEFAULT}"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
APP_NAME="Fan Control"
APP_EXECUTABLE="FanControl"
HELPER_EXECUTABLE="smc-helper"
if [[ -z ${SIGNING_IDENTITY:-} ]]; then
    SIGNING_IDENTITY="$(security find-identity -v -p codesigning | awk '/"Developer ID Application:/ && !found { print $2; found=1 }')" || SIGNING_IDENTITY=""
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
    xcrun notarytool submit "$1" "${options[@]}"
}

APP_DIR="${APP_NAME}.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

BUILD_DIR="${BUILD_DIR:-.build}"
PRODUCTS_DIR="$BUILD_DIR/products"
MODULE_CACHE_DIR="${MODULE_CACHE_DIR:-$BUILD_DIR/module-cache}"

MACOS_DEPLOYMENT_TARGET="${MACOS_DEPLOYMENT_TARGET:-13.0}"
ARCHS="${ARCHS:-arm64 x86_64}"
SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"

HELPER_SOURCES=(
    Core/SMC.swift
    Core/SystemStatus.swift
    Helper/main.swift
)

APP_SOURCES=(
    Core/*.swift
    Models/*.swift
    ViewModels/*.swift
    Views/*.swift
    App/*.swift
)

export MACOSX_DEPLOYMENT_TARGET="$MACOS_DEPLOYMENT_TARGET"
export CLANG_MODULE_CACHE_PATH="$MODULE_CACHE_DIR"

create_universal_binary() {
    local output="$1"
    shift

    if [ "$#" -eq 1 ]; then
        cp "$1" "$output"
    else
        lipo -create "$@" -output "$output"
    fi

    chmod +x "$output"
}

echo "=== Building Fan Control App Bundle ==="
echo "Deployment target: macOS $MACOS_DEPLOYMENT_TARGET"
echo "Architectures: $ARCHS"

rm -rf "$APP_DIR" "$PRODUCTS_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$PRODUCTS_DIR" "$MODULE_CACHE_DIR"

app_slices=()
helper_slices=()

for arch in $ARCHS; do
    target="${arch}-apple-macosx${MACOS_DEPLOYMENT_TARGET}"
    arch_dir="$PRODUCTS_DIR/$arch"
    helper_output="$arch_dir/$HELPER_EXECUTABLE"
    app_output="$arch_dir/$APP_EXECUTABLE"

    mkdir -p "$arch_dir"

    echo "Compiling $HELPER_EXECUTABLE for $arch..."
    swiftc \
        -target "$target" \
        -sdk "$SDK_PATH" \
        -o "$helper_output" \
        "${HELPER_SOURCES[@]}"

    echo "Compiling $APP_EXECUTABLE for $arch..."
    swiftc \
        -O -parse-as-library \
        -target "$target" \
        -sdk "$SDK_PATH" \
        -o "$app_output" \
        -framework Cocoa \
        -framework SwiftUI \
        -framework IOKit \
        "${APP_SOURCES[@]}"

    helper_slices+=("$helper_output")
    app_slices+=("$app_output")
done

echo "Creating app bundle binaries..."
create_universal_binary "$MACOS_DIR/$HELPER_EXECUTABLE" "${helper_slices[@]}"
create_universal_binary "$MACOS_DIR/$APP_EXECUTABLE" "${app_slices[@]}"

echo "Writing Info.plist..."
cat <<EOF > "$CONTENTS_DIR/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>$APP_EXECUTABLE</string>
    <key>CFBundleIdentifier</key>
    <string>com.pair.FanControl</string>
    <key>NSLocationUsageDescription</key>
    <string>Match fan profiles to your Wi-Fi network or a saved location.</string>
    <key>NSLocationWhenInUseUsageDescription</key>
    <string>Match fan profiles to your Wi-Fi network or a saved location.</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$BUILD_NUMBER</string>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>fr</string>
        <string>de</string>
        <string>es</string>
        <string>ko</string>
        <string>zh-Hans</string>
    </array>
    <key>LSMinimumSystemVersion</key>
    <string>$MACOS_DEPLOYMENT_TARGET</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
</dict>
</plist>
EOF

# The layered icon follows the light, dark, tinted and clear styles of macOS. Compiling it
# needs Xcode 26; the command line tools alone can only use the flat picture.
if xcrun actool AppIcon.icon --compile "$RESOURCES_DIR" --app-icon AppIcon --platform macosx \
    --minimum-deployment-target "$MACOS_DEPLOYMENT_TARGET" \
    --output-partial-info-plist "$PRODUCTS_DIR/icon.plist" > /dev/null 2>&1 \
    && [[ -f $RESOURCES_DIR/Assets.car && -f $RESOURCES_DIR/AppIcon.icns ]]; then
    echo "Compiled the application icon."
elif [[ ${REQUIRE_DMG:-} == 1 ]]; then
    echo "Error: a release needs Xcode 26 to compile AppIcon.icon." >&2
    exit 1
elif [ -f "app_icon.png" ]; then
    echo "Copying application icon..."
    iconset_dir="$PRODUCTS_DIR/AppIcon.iconset"
    mkdir -p "$iconset_dir"
    for size in 16 32 128 256 512; do
        sips -z "$size" "$size" app_icon.png --out "$iconset_dir/icon_${size}x${size}.png" >/dev/null
        sips -z "$((size * 2))" "$((size * 2))" app_icon.png --out "$iconset_dir/icon_${size}x${size}@2x.png" >/dev/null
    done
    iconutil -c icns "$iconset_dir" -o "$RESOURCES_DIR/AppIcon.icns"
else
    echo "Warning: app_icon.png not found. App bundle will use the default generic icon."
fi

if [ -d "Localization" ]; then
    echo "Copying localizations..."
    for localization_dir in Localization/*.lproj; do
        [ -d "$localization_dir" ] || continue
        cp -R "$localization_dir" "$RESOURCES_DIR/"
    done
fi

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
    notarize "$PRODUCTS_DIR/notarize.zip"
    xcrun stapler staple "$APP_DIR"
fi

# 8. Create a drag-and-drop DMG when possible. Some managed, sandboxed, or
# headless environments cannot provide the device service required by hdiutil;
# in that case, preserve the signed app in a Finder-installable ZIP instead.
echo "Packaging to DMG..."
rm -f "Fan Control.dmg"
rm -f "Fan Control.zip"
rm -rf dist
mkdir -p dist
cp -R "$APP_DIR" dist/
# Add a symbolic link to /Applications for easy drag-and-drop installation
ln -s /Applications dist/Applications

if hdiutil create -volname "Fan Control v$VERSION" -srcfolder dist -ov -format UDZO "Fan Control.dmg"; then
    rm -rf dist
    echo "Codesigning DMG..."
    codesign "${sign_args[@]}" "Fan Control.dmg"
    if [[ -n ${NOTARY_PROFILE:-} ]]; then
        notarize "Fan Control.dmg"
        xcrun stapler staple "Fan Control.dmg"
    fi
    echo "=== Build and Packaging Complete: 'Fan Control.dmg' created successfully ==="
else
    rm -f "Fan Control.dmg"
    rm -rf dist

    if [[ -n ${REQUIRE_DMG:-} ]]; then
        echo "Error: DMG packaging failed." >&2
        exit 1
    fi
    echo "Warning: DMG packaging failed; creating a ZIP fallback..."
    ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "Fan Control.zip"
    echo "=== Build and Packaging Complete: 'Fan Control.zip' created successfully ==="
fi
