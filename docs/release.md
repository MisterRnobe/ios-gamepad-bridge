# Release checklist

## Candidate 0.1-6

This revision keeps the existing package ID for upgrades from 0.1-5. It declares the firmware range and Substrate dependency, includes license notices and checksums, and removes packaging timestamps. The bridge retries a failed HID open once after two seconds, clears controls on disconnect and ignores a held Start on the first report. Pad Test shows names for the four extra inputs and limits button logging to calibration.

### Device check on 2026-12-16

The upgrade from 0.1-5 passed on iPad3,6 with iOS 10.3.4 and MobileSubstrate 0.9.6301. Installed files matched the package. Pad Test opened the HID device on its first attempt, and the tester reported a successful manual check. Both SDL mapping probes resolved button 6 to Start. The individual gameplay and reconnect scenarios below still need separate confirmation.

The distribution package updates only the maintainer and homepage metadata. Its data archive matches the device build byte for byte. See the release assets for the distribution checksum.

Original device package SHA-256 `5a18973023b45a1a2e6c069d03a4550e456711874d4cc93d3851a724e801474c`.

## Build and inspect

- [ ] Export the intended commit to an empty directory and run `./build.sh`. Record the commit, Xcode, SDK, ldid, Python and output SHA-256.
- [ ] Preserve the package, rebuild, and compare the two files with `cmp`. Byte equality is expected for the same build tools and inputs. It has not been established across toolchain versions.
- [ ] Inspect `ar t build/gamepad-bridge.deb` and `ar p build/gamepad-bridge.deb data.tar.gz | tar -tzf -`. Only Pad Test, its Info.plist and notices, and the adapter and its two-game filter belong in the payload.
- [ ] Confirm package maintainer contact, identifiers, display name, license, third-party notices and Git author metadata before making a repository public. Use GitHub Issues for support.

## Optional SDL integration tests

Use ARMv7 libraries from local builds. The SDL2 directory must have `include/SDL2`, `include-config-release/SDL2` and `libSDL2.a`. The SDL3 checkout needs `out/deps/sdl3/include` and `out/ipad4/sdl-build/libSDL3.a`.

```sh
export SDL2_BUILD=/path/to/flatout2-ipad4/work/ipad4/staging/sdl
export THUG2_ROOT=/path/to/thug2-r
bash map-test.sh
```

Extract build/maps.tgz in a temporary directory on the test iPad. Run map2 and map3 there. Both should exit 0 with `start:b6` and no `guide:b6`. This verifies the mapping for the recorded GUID. It does not exercise a physical button.

## Device checks before tagging

- [ ] On a test device, install the package from a clean state and verify its version with `dpkg -s local.u2.bridge`. Confirm that an upgrade from 0.1-5 also works.
- [ ] Open Pad Test with the pad disconnected. Pair the device and check stick centres, both triggers, D-pad diagonals, all four extra inputs and a full calibration. Check that regular use creates no button history in the log.
- [ ] Close Pad Test. In each game test connection before launch, connection during a session, disconnect while holding a direction, reconnect with + held, then release and press + again. Check pause, resume and input after device sleep.
- [ ] Verify THUG2 navigation and gameplay. In FlatOut 2 verify analog steering, D-pad steering and pause. Keep the two game configurations separate.
- [ ] Remove the package, refresh the app list, verify the filter and library are gone, and start both games without the bridge. Restore the user's preferred version.
- [ ] Tag only the tested commit. Publish the exact file tested with its SHA-256 and device matrix. Exclude diagnostic logs, map tests, toolchains and game assets.
