import AppKit
import SwiftUI
import XactoKit

public struct SettingsView: View {
    @EnvironmentObject var model: KeyboardModel
    public init() {}

    public var body: some View {
        TabView {
            GeneralPane().tabItem { Label("General", systemImage: "gearshape") }
            AutomationPane().tabItem { Label("Automation", systemImage: "wand.and.stars") }
            AppsPane().tabItem { Label("Apps", systemImage: "square.grid.2x2") }
            AboutPane().tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 520, height: 470)
    }
}

struct GeneralPane: View {
    @EnvironmentObject var model: KeyboardModel
    var body: some View {
        Form {
            Section {
                Toggle("Open Xacto Keyboard when I log in", isOn: $model.settings.launchAtLogin)
                Text("Status: \(model.loginItemStatus)").font(.caption).foregroundStyle(.secondary)
                if let e = model.loginItemError { Text(e).font(.caption).foregroundStyle(.red) }
            }
            Section("Changes") {
                Picker("Fade", selection: $model.settings.fadeMilliseconds) {
                    Text("Instant").tag(0)
                    Text("Quick").tag(200)
                    Text("Smooth").tag(350)
                    Text("Slow").tag(800)
                }
                Stepper("When you change it by hand, rules wait \(model.settings.manualOverrideMinutes) min",
                        value: $model.settings.manualOverrideMinutes, in: 5...240, step: 5)
            }
            Section("Hotkeys") {
                Toggle("Use hotkeys anywhere", isOn: $model.settings.hotkeysEnabled)
                Picker("Modifier keys", selection: $model.settings.hotkeyModifiers) {
                    ForEach(HotkeyModifiers.allCases, id: \.self) { Text($0.symbols).tag($0) }
                }
                .disabled(!model.settings.hotkeysEnabled)
                ForEach(Hotkeys.Action.allCases, id: \.rawValue) { a in
                    LabeledContent(a.label) { Text("\(model.settings.hotkeyModifiers.symbols)\(a.keyLabel)").font(.body.monospaced()) }
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct AutomationPane: View {
    @EnvironmentObject var model: KeyboardModel
    var body: some View {
        Form {
            Section("When you're away") {
                Toggle("Turn off when I'm away", isOn: $model.settings.idleOffEnabled)
                Stepper("After \(fmt(model.settings.idleMinutes)) without typing or touching the trackpad",
                        value: $model.settings.idleMinutes, in: 0.5...60, step: 0.5)
                    .disabled(!model.settings.idleOffEnabled)
                Text("It comes back the moment you type.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Battery") {
                Toggle("Turn off on battery when it's low", isOn: $model.settings.batteryRuleEnabled)
                Stepper("At \(model.settings.batteryBelowPercent)% or less", value: $model.settings.batteryBelowPercent, in: 5...80, step: 5)
                    .disabled(!model.settings.batteryRuleEnabled)
            }
            Section("Schedule") {
                Picker("Schedule", selection: $model.settings.scheduleMode) {
                    ForEach(ScheduleMode.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                if model.settings.scheduleMode != .off {
                    Picker("Effect", selection: $model.settings.scheduleEffect) {
                        ForEach(ScheduleEffect.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                }
                if model.settings.scheduleMode == .fixedTimes {
                    ClockPicker(label: "From", time: $model.settings.windowFrom)
                    ClockPicker(label: "To", time: $model.settings.windowTo)
                }
                if model.settings.scheduleMode == .sunsetToSunrise {
                    LabeledContent("Latitude") { TextField("Latitude", value: $model.settings.latitude, format: .number.precision(.fractionLength(0...4))).frame(width: 110) }
                    LabeledContent("Longitude") { TextField("Longitude", value: $model.settings.longitude, format: .number.precision(.fractionLength(0...4))).frame(width: 110) }
                    if let t = SunTimes.compute(date: Date(), latitude: model.settings.latitude, longitude: model.settings.longitude, timeZone: .current) {
                        Text("Today: sunrise \(clock(t.sunriseMinutes)), sunset \(clock(t.sunsetMinutes)).").font(.caption).foregroundStyle(.secondary)
                    }
                    Text("Your location stays on this Mac; it's only used to work out sunrise and sunset.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Light") {
                Toggle("Follow the screen: brighter keys when the screen is dim", isOn: $model.settings.followDisplay)
                if model.settings.followDisplay && !Monitors.displayBrightnessReadable {
                    Text("This Mac doesn't let apps read the built-in screen's brightness, so this has no effect here.").font(.caption).foregroundStyle(.orange)
                }
                Toggle("Let macOS adjust it in low light (Apple's sensor)", isOn: $model.settings.useAppleAutoBrightness)
                    .disabled(!(model.backlight?.ambientSensor ?? false) && model.unavailableReason != "Preview")
                if !(model.backlight?.ambientSensor ?? true) {
                    Text("This Mac has no ambient light sensor for the keyboard.").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func fmt(_ m: Double) -> String { m < 1 ? "\(Int(m * 60)) seconds" : (m == 1 ? "1 minute" : "\(m.formatted()) minutes") }
}

struct ClockPicker: View {
    let label: String
    @Binding var time: ClockTime
    var body: some View {
        DatePicker(label, selection: Binding(get: {
            Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: Date()) ?? Date()
        }, set: { d in
            let c = Calendar.current.dateComponents([.hour, .minute], from: d)
            time = ClockTime(c.hour ?? 0, c.minute ?? 0)
        }), displayedComponents: .hourAndMinute)
    }
}

func clock(_ minutes: Int) -> String {
    let d = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
    return d.formatted(date: .omitted, time: .shortened)
}

struct AppsPane: View {
    @EnvironmentObject var model: KeyboardModel
    var body: some View {
        Form {
            Section {
                Toggle("Use per-app rules", isOn: $model.settings.appRulesEnabled)
                Text("While one of these apps is in front, the keys go to its level. Example: full in Terminal, off in Keynote.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Rules") {
                if model.settings.appRules.isEmpty {
                    Text("No app rules yet. Add one below, or from the menu bar while you're in the app.").foregroundStyle(.secondary)
                }
                ForEach($model.settings.appRules) { $rule in
                    HStack {
                        Text(rule.name).frame(width: 140, alignment: .leading)
                        Slider(value: $rule.level, in: 0...1).accessibilityLabel("\(rule.name) brightness")
                        Text("\(Int((rule.level * 100).rounded()))%").monospacedDigit().frame(width: 44, alignment: .trailing)
                        Button { model.settings.appRules.removeAll { $0.bundleID == rule.bundleID } } label: { Image(systemName: "minus.circle") }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Remove the rule for \(rule.name)")
                    }
                }
                Button("Add an app…") { pickApp() }
            }
        }
        .formStyle(.grouped)
    }

    private func pickApp() {
        let p = NSOpenPanel()
        p.directoryURL = URL(fileURLWithPath: "/Applications")
        p.allowedContentTypes = [.application]
        p.allowsMultipleSelection = false
        p.prompt = "Add Rule"
        guard p.runModal() == .OK, let url = p.url, let b = Bundle(url: url), let id = b.bundleIdentifier else { return }
        let name = (b.object(forInfoDictionaryKey: "CFBundleDisplayName") ?? b.object(forInfoDictionaryKey: "CFBundleName")) as? String ?? url.deletingPathExtension().lastPathComponent
        model.settings.appRules.removeAll { $0.bundleID == id }
        model.settings.appRules.append(AppRule(bundleID: id, name: name, level: 1))
    }
}

struct AboutPane: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Xacto Keyboard").font(.title2.weight(.semibold))
            Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")").foregroundStyle(.secondary)
            Text("MacBook keyboard backlight control from the menu bar, with rules that do it for you. Runs entirely on this Mac: no network, no data collected.")
                .fixedSize(horizontal: false, vertical: true)
            Text("macOS has no public API for the keyboard backlight. Xacto Keyboard uses the same private system interface as other open-source tools, checks it before every use, and tells you if a macOS update changes it.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer()
            Text("MIT License · © 2026 FT LLC").font(.caption).foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
