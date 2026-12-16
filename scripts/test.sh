#!/bin/bash
# Compiles and runs the checks for rules, profiles, synchronization and updates.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/tests
for name in rule-tests sync-tests update-tests status-tests; do
    # Each test lists its own sources in the compile command of its header comment.
    command="$(sed -n 's|^//[[:space:]]*\(swiftc tools/.*\)|\1|p' "tools/$name/main.swift" | head -1)"
    sources="$(sed -E 's/^swiftc //; s/ -o .*//' <<< "$command")"
    [[ -n $sources ]] || { echo "No compile command in tools/$name/main.swift" >&2; exit 1; }
    # shellcheck disable=SC2086 # a list of file names without spaces
    swiftc $sources -o ".build/tests/$name"
    ".build/tests/$name"
done

# Exercise the actual SwiftUI label without starting the app or accessing the SMC.
swiftc -parse-as-library tools/menu-tests/*.swift Core/*.swift Models/*.swift \
    ViewModels/*.swift Views/*.swift App/{AppQuit,CloudSync,MenuBarController,MenuContent,UpdateController}.swift \
    -o .build/tests/menu-tests
.build/tests/menu-tests
