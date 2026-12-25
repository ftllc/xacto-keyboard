import Foundation

/// A per-app rule: while this app is in front, the backlight goes to `level`.
public struct AppRule: Codable, Equatable, Identifiable, Sendable {
    public var id: String { bundleID }
    public var bundleID: String
    public var name: String
    public var level: Double
    public init(bundleID: String, name: String, level: Double) { self.bundleID = bundleID; self.name = name; self.level = level }
}

public enum ScheduleMode: String, Codable, CaseIterable, Sendable {
    case off, fixedTimes, sunsetToSunrise

    public var label: String {
        switch self {
        case .off: "No schedule"
        case .fixedTimes: "Between set times"
        case .sunsetToSunrise: "Daylight (sunrise to sunset)"
        }
    }
}

/// What the night schedule does: keep the backlight off by day, or off by night.
public enum ScheduleEffect: String, Codable, CaseIterable, Sendable {
    case offDuringWindow, onlyDuringWindow

    public var label: String {
        switch self {
        case .offDuringWindow: "Off during this window"
        case .onlyDuringWindow: "Off outside this window"
        }
    }
}

/// Minutes after midnight, local time.
public struct ClockTime: Codable, Equatable, Sendable {
    public var minutes: Int
    public init(_ hour: Int, _ minute: Int = 0) { minutes = ((hour * 60 + minute) % 1440 + 1440) % 1440 }
    public init(minutes: Int) { self.minutes = ((minutes % 1440) + 1440) % 1440 }
    public var hour: Int { minutes / 60 }
    public var minute: Int { minutes % 60 }
}

public enum HotkeyModifiers: String, Codable, CaseIterable, Sendable {
    case controlOption, controlOptionCommand, shiftCommand, optionCommand

    public var symbols: String {
        switch self {
        case .controlOption: "⌃⌥"
        case .controlOptionCommand: "⌃⌥⌘"
        case .shiftCommand: "⇧⌘"
        case .optionCommand: "⌥⌘"
        }
    }
}

public struct XactoSettings: Codable, Equatable, Sendable {
    /// The level you picked (0…1). Rules apply on top of it.
    public var baseLevel: Double = 0.5
    public var presets: [Double] = [0, 0.25, 0.5, 0.75, 1]
    public var fadeMilliseconds: Int = 350
    /// After you change the level by hand while a rule is active, rules wait this long before taking over again.
    public var manualOverrideMinutes: Int = 30

    public var idleOffEnabled = true
    public var idleMinutes: Double = 2

    public var batteryRuleEnabled = false
    public var batteryBelowPercent = 20

    public var scheduleMode: ScheduleMode = .off
    public var scheduleEffect: ScheduleEffect = .offDuringWindow
    /// The window for .fixedTimes (wraps past midnight when `from` > `to`).
    public var windowFrom = ClockTime(8, 0)
    public var windowTo = ClockTime(18, 0)
    /// For .sunsetToSunrise (decimal degrees; north and east are positive).
    public var latitude: Double = 39.8
    public var longitude: Double = -98.6

    /// Brighter keys when the screen is dimmer (a stand-in for the room's light).
    public var followDisplay = false
    /// Hand control to Apple's own ambient-light auto-brightness for the keyboard, where the Mac has the sensor.
    public var useAppleAutoBrightness = false

    public var appRulesEnabled = true
    public var appRules: [AppRule] = []

    public var hotkeysEnabled = true
    public var hotkeyModifiers: HotkeyModifiers = .controlOption

    public var launchAtLogin = false

    public init() {}

    public static func decode(_ data: Data?) -> XactoSettings {
        guard let data, let s = try? JSONDecoder().decode(XactoSettings.self, from: data) else { return XactoSettings() }
        return s
    }

    public func encoded() -> Data { (try? JSONEncoder().encode(self)) ?? Data() }

    /// Next preset up or down from `level` (Off → 25% → … → 100%).
    public func preset(after level: Double, up: Bool) -> Double {
        let p = presets.sorted()
        if up { return p.first { $0 > level + 0.001 } ?? p.last ?? 1 }
        return p.last { $0 < level - 0.001 } ?? p.first ?? 0
    }
}
