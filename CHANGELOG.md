# Changelog

## [Unreleased]

## [1.0.1] · 2026-12-25 · *Open Sesame* 🪟
> Settings opens again from the menu bar.

- "Settings…" opens our own window and brings the app forward (a menu-bar-only app can't rely on SwiftUI's Settings scene)

## [1.0.0] · 2026-12-25 · *Native* 💡
> A native Swift rewrite of the Hammerspoon version: direct backlight control plus rules that run it for you.

- Native menu bar app (SwiftUI, macOS 13+, universal); no Hammerspoon, no System Settings automation
- Direct backlight control via CoreBrightness's KeyboardBrightnessClient (runtime-checked, graceful fallback), with native fades
- Slider, presets, global hotkeys (Carbon, configurable modifiers)
- Rules: off when idle, battery saver, schedule (set times or daylight), follow the screen, Apple ambient auto-brightness, per-app rules
- Hand changes (including F5/F6 and Control Center) pause the rules; pause/resume from the menu
- Launch at login (SMAppService), Settings window, Hammerspoon migration notes
- CI: unit tests, universal ad-hoc-signed .dmg/.zip, driver fallback smoke test
