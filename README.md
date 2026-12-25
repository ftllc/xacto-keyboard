<div align="center">

<img src="Resources/AppIcon-1024.png" width="128" alt="Xacto Keyboard app icon">

# 💡 Xacto Keyboard

**MacBook keyboard backlight control from the menu bar, with rules that do it for you.**

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-black) ![Universal](https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-ffb547) ![License MIT](https://img.shields.io/badge/license-MIT-blue)

</div>

The native successor to TransXacto Keyboard Control. No Hammerspoon, no System Settings clicking: it sets the backlight directly.

## ✨ Features
- **Slider and presets** (Off, 25, 50, 75, 100) in the menu bar, with smooth fades.
- **Global hotkeys** (no Accessibility permission): ⌃⌥↑ brighter, ⌃⌥↓ dimmer, ⌃⌥0 off and back on. The modifiers can be changed.
- **Off when you're away:** after N minutes without input, and back the moment you type.
- **Battery saver:** off on battery at or below X%.
- **Schedule:** between set times, or by daylight (sunrise to sunset for your coordinates, calculated on the Mac).
- **Follow the screen:** brighter keys when the screen is dim. Or hand control to **Apple's ambient-light auto-brightness** where the Mac has the sensor.
- **Per-app rules:** e.g. full in Terminal, off in Keynote. Add one from the menu while you're in the app.
- **Your hand wins:** change the level by hand (in the app, with F5/F6 or in Control Center) and the rules pause for 30 minutes (configurable), or pause them for an hour, 4 hours or until tomorrow.
- **Launch at login** (SMAppService) and a full **Settings** window.
- Runs entirely on your Mac: no network, nothing collected.

## 🔄 Coming from the Hammerspoon version
1. Quit Hammerspoon, or remove the TransXacto block from `~/.hammerspoon/init.lua` (look for "TransXacto Networks - Keyboard Brightness Control").
2. Install Xacto Keyboard (below) and open it once. Its icon appears in the menu bar.
3. Your old presets (Off, 50%, 100%) are buttons in the menu. It no longer opens System Settings or clicks its buttons.
4. Optional: Settings > General > Open at login.

## 📦 Install (test builds)
Download the .zip or .dmg from the latest release, move **Xacto Keyboard** to Applications, then **right-click > Open** the first time (test builds aren't notarized yet).

## 🔬 How it works
macOS has no public API for the keyboard backlight. Xacto Keyboard uses CoreBrightness's private `KeyboardBrightnessClient`, loaded at runtime:
- `copyKeyboardBacklightIDs` and `isKeyboardBuiltIn:` find the built-in keyboard;
- `brightnessForKeyboard:` reads the level;
- `setBrightness:fadeSpeed:commit:forKeyboard:` (or `setBrightness:forKeyboard:`) sets it;
- `enableAutoBrightness:forKeyboard:` switches Apple's ambient mode.

Every selector is checked with `responds(to:)` before use. If a Mac has no backlit keyboard, or a future macOS changes the class, the app says so instead of crashing.

The same approach is used by open-source tools such as [Lunar](https://github.com/alin23/Lunar) (`Headers/KeyboardBrightnessClient.h`) and [BetterOSD](https://github.com/zmlabs/better-osd) (`Services/KeyboardBrightnessClient.swift`). The archived [mac-keyboard-brightness](https://github.com/pirate/mac-keyboard-brightness) covers the pre-2015 method.

The screen brightness for "Follow the screen" comes from DisplayServices' `DisplayServicesGetBrightness`, as Lunar reads it. Idle time comes from `CGEventSource`, battery from IOKit power sources, and hotkeys from Carbon `RegisterEventHotKey`.

Because it uses private API, it isn't eligible for the Mac App Store. It's distributed here on GitHub.

## 🛠 Build
```sh
swift test                  # rules engine, schedule, sunrise/sunset, settings
scripts/package.sh          # universal .app, ad-hoc signed → dist/*.dmg and *.zip
swift run XactoSnapshots    # renders the menu screens to PNGs and reports what the backlight driver found
```
CI builds on GitHub's macOS runner, and tags `v*` make a draft release.

## 🧭 Layout
- `Sources/XactoKit/`: pure logic (the rules engine, schedule, sun times, settings). Unit-tested.
- `Sources/XactoUI/`: the backlight driver, system monitors, hotkeys and SwiftUI views.
- `Sources/XactoKeyboard/`: the menu bar app.
- `Sources/XactoSnapshots/`: offscreen screenshots plus a driver check.

## 📄 License
MIT © 2025 TransXacto Networks, © 2026 FT LLC.
