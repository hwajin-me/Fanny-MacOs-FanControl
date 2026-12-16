#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -project FanControl.xcodeproj -scheme FanControl -configuration Debug \
    -destination 'platform=macOS' -derivedDataPath .build/Xcode test
