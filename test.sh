#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
"${HOST_CC:-cc}" -std=c11 -Wall -Wextra -Werror src/report_test.c -o build/report-test
build/report-test
echo "HID decoder and pause tests passed"
if [[ "$(uname -s)" == Darwin ]]; then
    xcrun --sdk macosx clang -fobjc-arc -Wall -Wextra -Werror -framework Foundation \
        tests/profile_test.m -o build/profile-test
    build/profile-test
    echo "Profile mapping and neutral state tests passed"
fi
