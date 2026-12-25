<div align="center">

<a href="https://customdev.co"><img src="docs/banner.png" alt="Xacto Keyboard, a CustomDev Co. project" width="100%"></a>

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-black) ![Universal](https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-ffb547) ![License MIT](https://img.shields.io/badge/license-MIT-blue) ![Free](https://img.shields.io/badge/price-free-c9a45c)

**[Download the latest release](../../releases/latest)** · [Project page](https://customdev.co/projects/) · [CustomDev Co.](https://customdev.co)

</div>

A native menu bar app for the MacBook keyboard backlight: a slider and presets, global hotkeys, and **rules that run it for you**. It turns off when you step away and on when you type, saves battery, follows a schedule or the daylight, and remembers per-app levels.

<p align="center">
  <img src="docs/menu-dark.png" alt="Xacto Keyboard's menu in dark mode: a level meter at 100 percent, Your level slider at 50, presets Off to 100, the line 'Rule for Terminal', and Settings and Quit" width="320">
  &nbsp;&nbsp;
  <img src="docs/menu-light.png" alt="The menu in light mode at 50 percent" width="320">
</p>

The native successor to [TransXacto Keyboard Control](https://github.com/ftllc/transxacto-keyboard-control) (Hammerspoon). No Hammerspoon, and no clicking through System Settings: it sets the backlight directly.

## ✨ Features
- **Slider + presets** (Off, 25, 50, 75, 100), smooth native fades, and a meter showing what the keys are at right now and *why*.
- **Global hotkeys**, no Accessibility permission needed: **⌃⌥↑** brighter, **⌃⌥↓** dimmer, **⌃⌥0** off/on. The modifiers can be changed.
- **Off when you're away:** after N minutes idle, and back the moment you type.
- **Battery saver:** off on battery at or below X%.
- **Schedule:** between set times, or by daylight (sunrise to sunset, worked out on your Mac from coordinates you enter).
- **Follow the screen:** brighter keys when the screen is dim. Or hand it to **Apple's ambient-light auto-brightness** where the Mac has the sensor.
- **Per-app rules:** e.g. full in Terminal, off in Keynote. Add one from the menu while you're in the app.
- **Your hand wins:** change it by hand (the app, F5/F6 or Control Center) and the rules pause for 30 minutes (adjustable), or pause them yourself.
- **Open at login** and a full **Settings** window. Universal, no network access, nothing collected.

## 📦 Install
1. Download **XactoKeyboard-x.y.z.zip** (or the .dmg) from [Releases](../../releases/latest).
2. Unzip and drag **Xacto Keyboard** into **Applications**.
3. **The first time, right-click it and choose Open**, then **Open** again (current builds aren't notarized yet). If macOS still refuses: System Settings → Privacy & Security → **Open Anyway**.
4. A light icon appears in the **menu bar** (there's no Dock icon). Click it, and use **Settings…** for the rules.

### Coming from the Hammerspoon version
Quit Hammerspoon, or remove the TransXacto block from `~/.hammerspoon/init.lua`, so the two don't both run. Your old presets (Off, 50%, 100%) are buttons in the menu.

## ⌨️ Hotkeys
| Keys (default) | Does |
|---|---|
| ⌃⌥↑ | Brighter (next preset) |
| ⌃⌥↓ | Dimmer (previous preset) |
| ⌃⌥0 | Off / back on |

## 🔬 How it works
macOS has no public API for the keyboard backlight. Xacto Keyboard uses CoreBrightness's private `KeyboardBrightnessClient`, loaded at runtime, and checks every selector before using it:
- `copyKeyboardBacklightIDs` / `isKeyboardBuiltIn:` find the keyboard;
- `brightnessForKeyboard:` reads the level;
- `setBrightness:fadeSpeed:commit:forKeyboard:` sets it;
- `enableAutoBrightness:forKeyboard:` switches Apple's ambient mode.

On a Mac without a backlit keyboard, or if a future macOS changes the class, it says so instead of crashing. This is the same approach as [Lunar](https://github.com/alin23/Lunar) and [BetterOSD](https://github.com/zmlabs/better-osd). Because it uses private API, it's distributed here rather than on the Mac App Store.

## 🛠 Build from source
```sh
git clone https://github.com/ftllc/xacto-keyboard.git && cd xacto-keyboard
swift test                  # rules engine, schedule, sunrise/sunset (checked against NOAA tables), settings
scripts/package.sh          # universal app, ad-hoc signed → dist/XactoKeyboard-<version>.dmg and .zip
swift run XactoSnapshots    # renders the menu to PNGs and reports what the backlight driver found
```
**Layout:** `Sources/XactoKit` (pure logic, unit-tested) · `Sources/XactoUI` (backlight driver, monitors, hotkeys, views) · `Sources/XactoKeyboard` (the app) · `Sources/XactoSnapshots` · `Tests/`.

## 🙌 Credits
- Built by [CustomDev Co.](https://customdev.co), a project division of FT LLC.
- Grew out of TransXacto Keyboard Control by TransXacto Networks.
- Prior art on the private backlight interface: Lunar, BetterOSD, mac-keyboard-brightness.

## 📄 License
[MIT](LICENSE) © 2025 TransXacto Networks, © 2026 FT LLC.
