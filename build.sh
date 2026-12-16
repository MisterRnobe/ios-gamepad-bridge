#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source ./toolchain.sh
./test.sh
build_target() {
    local output="build/$1"
    shift
    "$cc" "${flags[@]}" "$@" -o "$output"
    ldid -S "$output"
}
build_target pad-probe -framework CoreBluetooth src/probe.m
build_target hid-probe src/hid.m
build_target U2Bridge.dylib -framework IOKit -dynamiclib -install_name @executable_path/U2Bridge.dylib src/bridge.m
build_target bridge-check src/check.m build/U2Bridge.dylib
build_target PadTest -framework UIKit src/tester.m
build_target open-test src/open-test.m
python3 package.py
python3 tests/check_package.py
shasum -a 256 build/gamepad-bridge.deb
