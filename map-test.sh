set -eu
dev="${LEGACY_XCODE:-$HOME/Downloads/Xcode.app}/Contents/Developer"
cc="$dev/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang"
flags=(-target armv7-apple-ios10.0 -isysroot "$dev/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk" -fobjc-arc -Wall -O2 -framework Foundation -framework GameController -framework UIKit -framework CoreGraphics -framework OpenGLES -framework QuartzCore -framework AudioToolbox -framework AVFoundation -framework CoreMotion -framework CoreAudio -weak_framework CoreHaptics -weak_framework Metal -framework CoreVideo -framework CoreBluetooth -liconv -framework CoreMedia -framework CoreFoundation -framework CoreText -framework ImageIO -weak_framework UniformTypeIdentifiers)
f=${SDL2_BUILD:-../flatout2-ipad4/work/ipad4/staging/sdl}
t=${THUG2_ROOT:-../thug2-r}
"$cc" "${flags[@]}" -I"$f/include" -I"$f/include/SDL2" -I"$f/include-config-release/SDL2" src/map-test.m "$f/libSDL2.a" build/U2Bridge.dylib -o build/map2
"$cc" "${flags[@]}" -DTEST3 -I"$t/out/deps/sdl3/include" src/map-test.m "$t/out/ipad4/sdl-build/libSDL3.a" build/U2Bridge.dylib -o build/map3
for f in build/map2 build/map3; do ldid -S "$f"; done
COPYFILE_DISABLE=1 tar -C build -czf build/maps.tgz map2 map3 U2Bridge.dylib
