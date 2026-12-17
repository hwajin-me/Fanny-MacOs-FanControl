#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -project Fanner.xcodeproj -scheme Fanner -configuration Debug \
    -destination 'platform=macOS' -derivedDataPath .build/Xcode test
