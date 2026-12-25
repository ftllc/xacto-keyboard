import Foundation

/// Everything the rules look at, sampled at one moment.
public struct Inputs: Equatable, Sendable {
    public var now: Date
    public var idleSeconds: Double
    public var onBattery: Bool
    public var batteryPercent: Int?
    public var frontmostBundleID: String?
    /// The built-in display's brightness, 0…1, when it can be read.
    public var displayBrightness: Double?
    /// Until when a hand-picked level wins over the app, schedule and follow-display rules.
    public var manualOverrideUntil: Date?

    public init(now: Date, idleSeconds: Double = 0, onBattery: Bool = false, batteryPercent: Int? = nil, frontmostBundleID: String? = nil,
                displayBrightness: Double? = nil, manualOverrideUntil: Date? = nil) {
        self.now = now; self.idleSeconds = idleSeconds; self.onBattery = onBattery; self.batteryPercent = batteryPercent
        self.frontmostBundleID = frontmostBundleID; self.displayBrightness = displayBrightness; self.manualOverrideUntil = manualOverrideUntil
    }
}

public enum Reason: Equatable, Sendable {
    case manual, manualOverride, idle, batteryLow, app(String), schedule, followDisplay, appleAuto

    public var label: String {
        switch self {
        case .manual: "Your setting"
        case .manualOverride: "Your setting (rules paused)"
        case .idle: "Off while you're away"
        case .batteryLow: "Off to save battery"
        case .app(let name): "Rule for \(name)"
        case .schedule: "Off by schedule"
        case .followDisplay: "Following the screen"
        case .appleAuto: "Apple auto-brightness"
        }
    }
}

public struct Decision: Equatable, Sendable {
    public var level: Double
    public var reason: Reason
    /// When true the app leaves the level to macOS (Apple's auto-brightness) and only sets it for overrides.
    public var handToApple: Bool = false
}

/// The rules, in order. Pure: the same inputs always give the same decision.
///   1. Idle: off after N minutes without input (comes back the moment you type).
///   2. Battery: off on battery at or below X%.
///   3. A hand-picked level during its override window.
///   4. Per-app rules.
///   5. The schedule.
///   6. Follow the screen, or Apple's auto-brightness.
///   7. Your level.
public enum Engine {
    public static func decide(_ i: Inputs, _ s: XactoSettings, timeZone: TimeZone = .current) -> Decision {
        let base = clamp(s.baseLevel)
        if s.idleOffEnabled && i.idleSeconds >= s.idleMinutes * 60 { return Decision(level: 0, reason: .idle) }
        if s.batteryRuleEnabled && i.onBattery, let p = i.batteryPercent, p <= s.batteryBelowPercent { return Decision(level: 0, reason: .batteryLow) }
        if let until = i.manualOverrideUntil, i.now < until { return Decision(level: base, reason: .manualOverride) }
        if s.appRulesEnabled, let b = i.frontmostBundleID, let r = s.appRules.first(where: { $0.bundleID == b }) {
            return Decision(level: clamp(r.level), reason: .app(r.name))
        }
        if Schedule.forcesOff(at: i.now, settings: s, timeZone: timeZone) { return Decision(level: 0, reason: .schedule) }
        if s.useAppleAutoBrightness { return Decision(level: base, reason: .appleAuto, handToApple: true) }
        if s.followDisplay, let d = i.displayBrightness { return Decision(level: followLevel(display: d, base: base), reason: .followDisplay) }
        return Decision(level: base, reason: .manual)
    }

    /// Dim screen → brighter keys, up to your level; a bright screen (a bright room) → keys off.
    public static func followLevel(display: Double, base: Double) -> Double {
        let d = clamp(display)
        if d >= 0.8 { return 0 }
        return clamp(base * (0.8 - d) / 0.8 * 1.25).rounded(toPlaces: 2).clampedMax(base)
    }

    /// Fade steps from `from` to `to` over `ms` milliseconds, about one step per 16 ms.
    public static func fadeSteps(from: Double, to: Double, ms: Int) -> [Double] {
        let n = max(1, ms / 16)
        guard ms > 0, abs(to - from) > 0.001 else { return [clamp(to)] }
        return (1...n).map { k in
            let t = Double(k) / Double(n)
            let eased = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2   // ease in-out
            return clamp(from + (to - from) * eased)
        }
    }

    static func clamp(_ v: Double) -> Double { min(1, max(0, v)) }
}

extension Double {
    func rounded(toPlaces p: Int) -> Double { let m = pow(10, Double(p)); return (self * m).rounded() / m }
    func clampedMax(_ m: Double) -> Double { Swift.min(self, m) }
}
