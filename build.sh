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
cc="$dev/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang"
flags=(-target armv7-apple-ios10.0 -isysroot "$dev/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk" -fobjc-arc -Wall -O2 -framework Foundation -framework GameController)
"$cc" "${flags[@]}" -framework IOKit -dynamiclib -install_name @executable_path/U2Bridge.dylib src/bridge.m -o build/U2Bridge.dylib
ldid -S build/U2Bridge.dylib
"$cc" "${flags[@]}" src/check.m build/U2Bridge.dylib -o build/bridge-check
ldid -S build/bridge-check
"$cc" "${flags[@]}" -framework UIKit src/tester.m -o build/PadTest
ldid -S build/PadTest
python3 package.py
"$cc" "${flags[@]}" src/open-test.m -o build/open-test
ldid -S build/open-test
