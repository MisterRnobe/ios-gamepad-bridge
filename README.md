# Gamepad Bridge

Use an **8BitDo Ultimate 2 Wireless** over Bluetooth with two SDL game ports on a jailbroken iPad 4 running iOS 10.3.4. The package contains a GameController adapter and **Pad Test**, a standalone input viewer with a guided button check.

**Status — experimental.** The 0.1-6 release candidate passed a manual smoke test on an iPad 4 running iOS 10.3.4 after an upgrade from 0.1-5. See the [release checklist](docs/release.md).

## Compatibility

| Component | Tested configuration |
| --- | --- |
| Hardware | iPad3,6, ARMv7, iOS 10.3.4 |
| Environment | Socket, Cydia Substrate 0.9.6301, Substrate Safe Mode 0.9.6001 |
| Controller | 8BitDo Ultimate 2 Wireless, Bluetooth LE, VID 2dc8, PID 6012 |
| THUG2 port | SDL3, `local.thug2.ipad`. Hot connection, gameplay and pause |
| FlatOut 2 port | SDL2, `local.fo2.ipad4`. Gameplay, pause and analog steering after configuring the game |

The filter in [package.py](package.py) enables the adapter **only for these bundle IDs**. Check your app's Info.plist before building. Other editions can have different IDs. Games, SDKs and controller firmware are separate from this project.

### What works

The adapter reads one controller through IOHIDManager. It decodes input report 1, presents a polling profile through GameController, and keeps native controllers in the list. SDL's legacy MFi pause button is mapped to Start for this controller. Pad Test loads the adapter directly, so a working tester alone cannot confirm that Substrate loaded it in a game.

### Limits

- Only one matching pad at a time. No vibration or motion controls.
- Games must poll the controls. The profile implements a subset of Extended Gamepad selectors. Event handlers for individual buttons and axes are not dispatched. Readers can observe adjacent reports across multiple queries.
- Pad Test displays all 24 button bits. L4, R4, PL and PR have distinct bits on the tested device, but the iOS 10 SDL mapping does not expose them as separate actions. Stick clicks and auxiliary buttons also depend on the SDL version.
- Other iOS versions, controller modes and hardware are unverified. The package targets 32-bit iOS 10. The adapter uses platform interfaces that can change across OS versions.

Download the experimental [0.1-6 package and checksums](https://github.com/MisterRnobe/ios-gamepad-bridge/releases/tag/v0.1-6). Report problems in [GitHub Issues](https://github.com/MisterRnobe/ios-gamepad-bridge/issues).

## Build from source

On a Mac, install the host command line tools, Python 3, `ldid`, and an Xcode with an ARMv7 toolchain and iPhoneOS SDK. The tested combination uses Xcode 13.4.1 and SDK 15.5. Keep the legacy Xcode alongside your normal installation.

```sh
export LEGACY_XCODE="$HOME/Downloads/Xcode.app"
./build.sh
```

The build runs host tests, signs the ARMv7 programs with ldid, validates the package and prints its SHA-256. Output is `build/gamepad-bridge.deb`. Neither game checkout is required for this step. To run just the host tests, use `./test.sh` (C decoder everywhere, Objective-C profile on macOS).

## Install and test

1. Use a test device with a working jailbreak and Substrate. Close both games. Keep the previous package available for rollback.
2. Transfer the package to the iPad. From its directory run `dpkg -i gamepad-bridge.deb` as root. Refresh the app list with `uicache` as mobile. Check that the **Pad Test** icon appears.
3. Pair the controller in Bluetooth settings. Open Pad Test and try both sticks, triggers and the D-pad. The Russian button **Проверить доп. кнопки** starts a 36-second guided check. Release all buttons first, then press and release the indicated control once per step.
4. Close Pad Test. Start a supported game and press A. Check that + pauses in gameplay. If input is missing, verify the bundle ID and Substrate installation. In a game log, `U2Bridge open 0` means the HID manager opened. `U2Bridge connected` confirms the first valid report.

FlatOut 2 sends both steering inputs to axis X during races. If menu navigation works but the car drives straight, check that the game uses the controller and binds both steering directions to X. Back up the control settings before editing. The package never changes game files. See the [port-specific notes](docs/development-ru.md#pause-и-руль-в-01-5).

To remove the package, close the apps, run `dpkg -r local.u2.bridge` as root and refresh the app list again. Relaunch the games. This leaves Substrate and game preferences intact.

## Diagnostics and privacy

Pad Test overwrites its container's `tmp/bridge.log` at launch. During calibration it records button masks, report counts and a summary of changed bits. The optional `hid-probe` command prints raw HID data. Review logs before sharing them. Diagnostic binaries and SDL test executables stay outside the package.

For optional integration tests and deployment checks see [docs/release.md](docs/release.md). The [development log](docs/development-ru.md) includes the observed report layout and device measurements in Russian.

## License and credits

Original code is available under the [MIT license](LICENSE). [MFiWrapper](https://github.com/meancoot/MFiWrapper) was an architectural reference. The adapter implements its own HID decoding and polling profile. The modified SDL mapping and its license are documented in [NOTICE](NOTICE).
