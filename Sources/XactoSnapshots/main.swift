import AppKit
import SwiftUI
import XactoKit
import XactoUI

// Renders the menu panel and settings panes to PNGs (ImageRenderer, no window server). AppKit-backed controls
// (sliders, pickers, toggles, steppers) may draw as placeholders; layout, text and custom controls are what this checks.

@MainActor
func render<V: View>(_ view: V, scheme: ColorScheme, name: String, dir: URL) {
    let content = view
        .background(scheme == .dark ? Color(nsColor: NSColor(white: 0.16, alpha: 1)) : Color(nsColor: NSColor(white: 0.97, alpha: 1)))
        .environment(\.colorScheme, scheme)
    let r = ImageRenderer(content: content)
    r.scale = 2
    guard let cg = r.cgImage, let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { print("FAILED \(name)"); return }
    let url = dir.appendingPathComponent("\(name)-\(scheme == .dark ? "dark" : "light").png")
    try? png.write(to: url)
    print("wrote \(url.lastPathComponent) \(cg.width)x\(cg.height)")
}

let dir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "snapshots")
try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

MainActor.assumeIsolated {
    var s = XactoSettings()
    s.baseLevel = 0.5
    s.appRules = [AppRule(bundleID: "com.apple.Terminal", name: "Terminal", level: 1), AppRule(bundleID: "com.apple.iWork.Keynote", name: "Keynote", level: 0)]
    for scheme in [ColorScheme.light, .dark] {
        let m1 = KeyboardModel(backlight: nil, settings: s); m1.preview(level: 0.5, reason: .manual, otherApp: ("com.apple.Safari", "Safari"))
        render(MenuView().environmentObject(m1), scheme: scheme, name: "menu-manual", dir: dir)
        render(MenuView().environmentObject(m1).environment(\.snapshotMode, true), scheme: scheme, name: "readme-menu", dir: dir)
        let m5 = KeyboardModel(backlight: nil, settings: s); m5.preview(level: 1, reason: .app("Terminal"), otherApp: ("com.apple.Terminal", "Terminal"))
        render(MenuView().environmentObject(m5).environment(\.snapshotMode, true), scheme: scheme, name: "readme-menu-rule", dir: dir)
        let m2 = KeyboardModel(backlight: nil, settings: s); m2.preview(level: 1, reason: .app("Terminal"), otherApp: ("com.apple.Terminal", "Terminal"))
        render(MenuView().environmentObject(m2), scheme: scheme, name: "menu-app-rule", dir: dir)
        let m3 = KeyboardModel(backlight: nil, settings: s); m3.preview(level: 0, reason: .idle)
        render(MenuView().environmentObject(m3), scheme: scheme, name: "menu-idle", dir: dir)
        let m4 = KeyboardModel(backlight: nil, settings: s); m4.preview(level: 0.5, reason: .manualOverride, otherApp: ("com.apple.Terminal", "Terminal"))
        render(MenuView().environmentObject(m4), scheme: scheme, name: "menu-override", dir: dir)
        render(AboutPaneSnapshot(), scheme: scheme, name: "about", dir: dir)
    }
    // the real hardware path on this Mac (a Mac mini has no backlit keyboard: this shows the fallback message)
    let real = Backlight.shared
    print("backlight available=\(real.available) reason=\(real.unavailableReason ?? "-") ambient=\(real.ambientSensor) nativeFade=\(real.hasNativeFade)")
    print("display brightness readable=\(Monitors.displayBrightnessReadable) battery=\(Monitors.battery()) idle=\(Int(Monitors.idleSeconds()))s")
}

struct AboutPaneSnapshot: View {
    var body: some View { Text("Settings panes use Form (AppKit-backed); checked in the app.").padding() }
}
