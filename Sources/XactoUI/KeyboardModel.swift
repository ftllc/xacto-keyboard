import AppKit
import ServiceManagement
import SwiftUI
import XactoKit

@MainActor
public final class KeyboardModel: ObservableObject {
    @Published public var settings: XactoSettings { didSet { settingsChanged(from: oldValue) } }
    @Published public private(set) var level: Double = 0
    @Published public private(set) var reason: Reason = .manual
    @Published public private(set) var rulesPausedUntil: Date?
    @Published public private(set) var lastOtherApp: (bundleID: String, name: String)?
    @Published public private(set) var loginItemError: String?

    public let backlight: Backlight?
    public var available: Bool { backlight?.available ?? false }
    public var unavailableReason: String? { backlight == nil ? "Preview" : backlight?.unavailableReason }

    private static let key = "settings.v1"
    private var timer: Timer?
    private var lastApplied: Double?
    private var lastOn: Double = 0.5
    private var manualOverrideUntil: Date?
    private let hotkeys = Hotkeys()
    private var fadeTimer: Timer?

    /// `backlight: nil` makes a preview model (the snapshot tool): no hardware, no timers.
    public init(backlight: Backlight? = .shared, settings: XactoSettings? = nil) {
        self.backlight = backlight
        self.settings = settings ?? XactoSettings.decode(UserDefaults.standard.data(forKey: Self.key))
        if let b = backlight, let l = b.level() { level = l; lastApplied = l }
    }

    public func preview(level: Double, reason: Reason, otherApp: (String, String)? = nil) {
        self.level = level
        self.reason = reason
        lastOtherApp = otherApp.map { (bundleID: $0.0, name: $0.1) }
    }

    // MARK: - Lifecycle

    public func start() {
        guard backlight != nil, timer == nil else { return }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] n in
            let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated {
                guard let self, let app, let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier else { return }
                self.lastOtherApp = (id, app.localizedName ?? id)
                self.tick()
            }
        }
        if let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier {
            lastOtherApp = (id, app.localizedName ?? id)
        }
        registerHotkeys()
        applyAppleAuto()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        tick()
    }

    // MARK: - The loop

    func inputs(now: Date = Date()) -> Inputs {
        let bat = Monitors.battery()
        return Inputs(now: now, idleSeconds: Monitors.idleSeconds(), onBattery: bat.onBattery, batteryPercent: bat.percent,
                      frontmostBundleID: lastOtherApp?.bundleID, displayBrightness: settings.followDisplay ? Monitors.displayBrightness() : nil,
                      manualOverrideUntil: [manualOverrideUntil, rulesPausedUntil].compactMap { $0 }.max())
    }

    func tick() {
        guard let b = backlight, b.available else { return }
        noticeHardwareChange(b)
        if let p = rulesPausedUntil, Date() >= p { rulesPausedUntil = nil }
        let d = Engine.decide(inputs(), settings)
        reason = d.reason
        if d.handToApple {
            level = b.level() ?? level
            lastApplied = nil
            return
        }
        apply(d.level)
    }

    /// The level keys (F5/F6, Control Center) changed it: take that as your new level, and pause rules for a while.
    private func noticeHardwareChange(_ b: Backlight) {
        guard fadeTimer == nil, let last = lastApplied, let now = b.level(), abs(now - last) > 0.04,
              reason != .idle, reason != .appleAuto else { return }
        lastApplied = now
        level = now
        setLevel(now, byHand: true)
    }

    private func apply(_ target: Double) {
        guard let b = backlight, b.available else { return }
        if let last = lastApplied, abs(last - target) < 0.005 { return }
        let from = b.level() ?? level
        lastApplied = target
        if target > 0.01 { lastOn = target }
        fadeTimer?.invalidate()
        fadeTimer = nil
        if b.hasNativeFade || settings.fadeMilliseconds == 0 {
            b.set(target, fadeMilliseconds: settings.fadeMilliseconds)
            level = target
            return
        }
        var steps = Engine.fadeSteps(from: from, to: target, ms: settings.fadeMilliseconds)
        fadeTimer = Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { [weak self] t in
            MainActor.assumeIsolated {
                guard let self, !steps.isEmpty else { t.invalidate(); self?.fadeTimer = nil; return }
                let v = steps.removeFirst()
                b.set(v, fadeMilliseconds: 0)
                self.level = v
                if steps.isEmpty { t.invalidate(); self.fadeTimer = nil }
            }
        }
    }

    // MARK: - Actions

    /// Your level. While a rule is in charge, picking a level by hand pauses the rules for `manualOverrideMinutes`.
    public func setLevel(_ v: Double, byHand: Bool = true) {
        let ruleActive: Bool = {
            switch reason { case .manual, .manualOverride: false; default: true }
        }()
        if byHand && ruleActive && reason != .idle {
            manualOverrideUntil = Date().addingTimeInterval(Double(settings.manualOverrideMinutes) * 60)
        }
        settings.baseLevel = min(1, max(0, v))
        tick()
    }

    public func step(up: Bool) { setLevel(settings.preset(after: settings.baseLevel, up: up)) }

    public func toggle() { setLevel(settings.baseLevel > 0.01 ? 0 : max(lastOn, 0.25)) }

    public func pauseRules(hours: Double) {
        rulesPausedUntil = Date().addingTimeInterval(hours * 3600)
        tick()
    }

    public func resumeRules() {
        rulesPausedUntil = nil
        manualOverrideUntil = nil
        tick()
    }

    public func addRuleForLastApp(level: Double) {
        guard let a = lastOtherApp else { return }
        settings.appRules.removeAll { $0.bundleID == a.bundleID }
        settings.appRules.append(AppRule(bundleID: a.bundleID, name: a.name, level: level))
    }

    // MARK: - Settings side effects

    private func settingsChanged(from old: XactoSettings) {
        guard backlight != nil else { return }
        UserDefaults.standard.set(settings.encoded(), forKey: Self.key)
        if old.hotkeysEnabled != settings.hotkeysEnabled || old.hotkeyModifiers != settings.hotkeyModifiers { registerHotkeys() }
        if old.useAppleAutoBrightness != settings.useAppleAutoBrightness { applyAppleAuto() }
        if old.launchAtLogin != settings.launchAtLogin { applyLoginItem() }
        tick()
    }

    private func registerHotkeys() {
        guard settings.hotkeysEnabled else { hotkeys.unregisterAll(); return }
        hotkeys.register(settings.hotkeyModifiers, actions: [
            .brighter: { [weak self] in MainActor.assumeIsolated { self?.step(up: true) } },
            .dimmer: { [weak self] in MainActor.assumeIsolated { self?.step(up: false) } },
            .toggle: { [weak self] in MainActor.assumeIsolated { self?.toggle() } },
        ])
    }

    private func applyAppleAuto() {
        guard let b = backlight, b.available, b.ambientSensor else { return }
        b.setAppleAuto(settings.useAppleAutoBrightness)
    }

    private func applyLoginItem() {
        do {
            if settings.launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginItemError = nil
        } catch {
            loginItemError = "macOS didn't allow it: \(error.localizedDescription). Move the app to Applications and try again."
        }
    }

    public var loginItemStatus: String {
        switch SMAppService.mainApp.status {
        case .enabled: "On"
        case .requiresApproval: "Waiting for your OK in System Settings > General > Login Items"
        case .notRegistered: "Off"
        case .notFound: "Unavailable (move the app to Applications)"
        @unknown default: "Unknown"
        }
    }
}
