#!/bin/bash
# Unit tests for DotdoCore. With only the Command Line Tools installed (no Xcode), SwiftPM does not
# find the Swift Testing framework or its macro plugin on its own, so point it at them.
set -euo pipefail
cd "$(dirname "$0")/.."
CLT=/Library/Developer/CommandLineTools
FW="$CLT/Library/Developer/Frameworks"
LIB="$CLT/Library/Developer/usr/lib"  # lib_TestingInterop.dylib
swift test \
  -Xswiftc -F -Xswiftc "$FW" \
  -Xswiftc -plugin-path -Xswiftc "$CLT/usr/lib/swift/host/plugins/testing" \
  -Xlinker -rpath -Xlinker "$FW" \
  -Xlinker -rpath -Xlinker "$LIB" "$@"
