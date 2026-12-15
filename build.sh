#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dev="${LEGACY_XCODE:-$HOME/Downloads/Xcode.app}/Contents/Developer"
mkdir -p build
"$dev/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang" \
  -target armv7-apple-ios10.0 -isysroot "$dev/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk" \
  -Wall -Wextra -O2 -fobjc-arc -framework Foundation -framework CoreBluetooth \
  -framework GameController src/probe.m -o build/pad-probe
ldid -S build/pad-probe
"$dev/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang" \
  -target armv7-apple-ios10.0 -isysroot "$dev/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk" \
  -Wall -Wextra -O2 -fobjc-arc -framework Foundation src/hid.m -o build/hid-probe
ldid -S build/hid-probe
