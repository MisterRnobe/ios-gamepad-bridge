# Sourced by the two iOS build scripts.
fail() { printf '%s\n' "$*" >&2; exit 1; }
for tool in ldid python3; do
    command -v "$tool" >/dev/null || fail "Missing $tool. See README.md."
done
dev="${LEGACY_XCODE:-$HOME/Downloads/Xcode.app}/Contents/Developer"
cc="$dev/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang"
sdk="$dev/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk"
[[ -x "$cc" && -d "$sdk" ]] || fail "Set LEGACY_XCODE to Xcode 13.4.1's .app directory (armv7 SDK required)."
flags=(-target armv7-apple-ios10.0 -isysroot "$sdk" -fobjc-arc -Wall -O2 -framework Foundation -framework GameController)
