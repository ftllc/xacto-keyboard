import AppKit
import SwiftUI
import XactoKit

/// Set by the snapshot tool: draw SwiftUI stand-ins for AppKit-backed controls (slider, menus, buttons), which an offscreen
/// renderer can't draw. Never set in the app.
public struct SnapshotModeKey: EnvironmentKey { public static let defaultValue = false }
public extension EnvironmentValues { var snapshotMode: Bool { get { self[SnapshotModeKey.self] } set { self[SnapshotModeKey.self] = newValue } } }

struct StandInButton: View {
    let title: String
    var body: some View {
        Text(title).font(.callout).padding(.horizontal, 10).frame(minHeight: 24)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.09)))
    }
}

/// The menu bar panel: the level, why it's at that level, presets, quick actions.
public struct MenuView: View {
    @EnvironmentObject var model: KeyboardModel
    @Environment(\.snapshotMode) private var snapshot
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Label("Keyboard light", systemImage: model.level > 0.01 ? "light.max" : "light.min")
                    .font(.headline)
                Spacer()
                Text("\(Int((model.level * 100).rounded()))%")
                    .font(.title3.monospacedDigit().weight(.semibold))
                    .accessibilityLabel("Brightness \(Int((model.level * 100).rounded())) percent")
            }

            if !model.available, let why = model.unavailableReason, why != "Preview" {
                Label(why, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            LevelBar(level: model.level)

            Text("Your level").font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 2)
            if snapshot {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.15)).frame(height: 4)
                        Capsule().fill(Color.accentColor).frame(width: g.size.width * model.settings.baseLevel, height: 4)
                        Circle().fill(.white).shadow(radius: 1).frame(width: 18, height: 18).offset(x: g.size.width * model.settings.baseLevel - 9)
                    }.frame(maxHeight: .infinity)
                }.frame(height: 22)
            } else {
                Slider(value: Binding(get: { model.settings.baseLevel }, set: { model.setLevel($0) }), in: 0...1)
                    .accessibilityLabel("Your brightness")
                    .disabled(!model.available && model.unavailableReason != "Preview")
            }

            HStack(spacing: 6) {
                ForEach(model.settings.presets, id: \.self) { p in
                    PresetButton(value: p, selected: abs(model.settings.baseLevel - p) < 0.01) { model.setLevel(p) }
                }
            }

            HStack(spacing: 6) {
                Image(systemName: icon(for: model.reason)).foregroundStyle(.secondary).accessibilityHidden(true)
                Text(model.reason.label).font(.callout).foregroundStyle(.secondary)
                Spacer()
                if snapshot {
                    Text(model.reason == .manualOverride ? "Resume rules" : "Pause rules ⌄").font(.callout).foregroundStyle(Color.accentColor)
                } else if model.rulesPausedUntil != nil || model.reason == .manualOverride {
                    Button("Resume rules") { model.resumeRules() }.buttonStyle(.link).font(.callout)
                } else {
                    Menu("Pause rules") {
                        Button("For 1 hour") { model.pauseRules(hours: 1) }
                        Button("For 4 hours") { model.pauseRules(hours: 4) }
                        Button("Until tomorrow") { model.pauseRules(hours: 12) }
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .font(.callout)
                }
            }

            if let app = model.lastOtherApp {
                Divider()
                HStack {
                    Text("In \(app.name):").font(.callout)
                    Spacer()
                    if let r = model.settings.appRules.first(where: { $0.bundleID == app.bundleID }) {
                        Text("\(Int(r.level * 100))% rule").font(.callout).foregroundStyle(.secondary)
                        if snapshot { Text("Remove").font(.callout).foregroundStyle(Color.accentColor) } else {
                            Button("Remove") { model.settings.appRules.removeAll { $0.bundleID == app.bundleID } }.buttonStyle(.link).font(.callout)
                        }
                    } else if snapshot {
                        Text("Always use \(Int((model.settings.baseLevel * 100).rounded()))% here").font(.callout).foregroundStyle(Color.accentColor)
                    } else {
                        Button("Always use \(Int((model.settings.baseLevel * 100).rounded()))% here") { model.addRuleForLastApp(level: model.settings.baseLevel) }
                            .buttonStyle(.link).font(.callout)
                    }
                }
            }

            Divider()
            HStack {
                if snapshot { StandInButton(title: "Settings…") } else {
                    Button("Settings…") { SettingsWindow.shared.show(model: model) }.keyboardShortcut(",")
                }
                Spacer()
                if model.settings.hotkeysEnabled {
                    Text("\(model.settings.hotkeyModifiers.symbols)↑ ↓ 0").font(.caption.monospaced()).foregroundStyle(.secondary)
                        .help("Brighter, dimmer, off/on")
                }
                Spacer()
                if snapshot { StandInButton(title: "Quit") } else {
                    Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut("q")
                }
            }
        }
        .padding(16)
        .frame(width: 320)
    }

    private func icon(for r: Reason) -> String {
        switch r {
        case .manual, .manualOverride: "hand.raised"
        case .idle: "moon.zzz"
        case .batteryLow: "battery.25"
        case .app: "app.badge"
        case .schedule: "clock"
        case .followDisplay: "sun.max"
        case .appleAuto: "sparkles"
        }
    }
}

/// A custom-drawn level meter (what the keys are at right now, including rules).
struct LevelBar: View {
    let level: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.10))
                Capsule().fill(LinearGradient(colors: [.orange.opacity(0.7), .yellow], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(8, g.size.width * level))
                    .opacity(level > 0.005 ? 1 : 0)
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

struct PresetButton: View {
    let value: Double
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(value < 0.005 ? "Off" : "\(Int((value * 100).rounded()))")
                .font(.callout.weight(.semibold).monospacedDigit())
                .frame(maxWidth: .infinity, minHeight: 32)
                .foregroundStyle(selected ? Color.white : Color.primary)
                .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Color.accentColor : Color.primary.opacity(0.07)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(value < 0.005 ? "Off" : "\(Int((value * 100).rounded())) percent")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The Settings window. A menu-bar-only app (LSUIElement) can't rely on SwiftUI's Settings scene or the
/// showSettingsWindow: action (they often do nothing), so we keep our own window and bring the app forward first.
@MainActor
public final class SettingsWindow {
    public static let shared = SettingsWindow()
    private var window: NSWindow?

    public func show(model: KeyboardModel) {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView().environmentObject(model))
            let w = NSWindow(contentViewController: host)
            w.title = "Xacto Keyboard Settings"
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false
            w.setContentSize(NSSize(width: 520, height: 470))
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }
}
