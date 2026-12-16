#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/../.."
xcodebuild -project FanControl.xcodeproj -scheme thermal-load -configuration Release \
    -derivedDataPath .build/Xcode build
ditto .build/Xcode/Build/Products/Release/thermal-load tools/thermal-load/thermal-load
