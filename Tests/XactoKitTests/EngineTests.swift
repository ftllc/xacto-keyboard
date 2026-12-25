import XCTest
@testable import XactoKit

final class EngineTests: XCTestCase {
    let utc = TimeZone(identifier: "UTC")!
    func at(_ h: Int, _ m: Int = 0) -> Date {
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 25; c.hour = h; c.minute = m
        var cal = Calendar(identifier: .gregorian); cal.timeZone = utc
        return cal.date(from: c)!
    }

    func testManualByDefault() {
        var s = XactoSettings(); s.baseLevel = 0.6
        XCTAssertEqual(Engine.decide(Inputs(now: at(12)), s, timeZone: utc), Decision(level: 0.6, reason: .manual))
    }

    func testIdleTurnsOffAndBeatsEverything() {
        var s = XactoSettings(); s.idleMinutes = 2; s.appRules = [AppRule(bundleID: "com.apple.Terminal", name: "Terminal", level: 1)]
        let d = Engine.decide(Inputs(now: at(12), idleSeconds: 121, frontmostBundleID: "com.apple.Terminal", manualOverrideUntil: at(13)), s, timeZone: utc)
        XCTAssertEqual(d, Decision(level: 0, reason: .idle))
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), idleSeconds: 119), s, timeZone: utc).reason, .manual)
    }

    func testIdleRuleOff() {
        var s = XactoSettings(); s.idleOffEnabled = false
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), idleSeconds: 10_000), s, timeZone: utc).reason, .manual)
    }

    func testBatteryRule() {
        var s = XactoSettings(); s.batteryRuleEnabled = true; s.batteryBelowPercent = 20
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), onBattery: true, batteryPercent: 20), s, timeZone: utc).reason, .batteryLow)
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), onBattery: true, batteryPercent: 21), s, timeZone: utc).reason, .manual)
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), onBattery: false, batteryPercent: 5), s, timeZone: utc).reason, .manual)
    }

    func testAppRuleAndOverride() {
        var s = XactoSettings(); s.baseLevel = 0.3
        s.appRules = [AppRule(bundleID: "com.apple.Terminal", name: "Terminal", level: 1), AppRule(bundleID: "com.apple.iWork.Keynote", name: "Keynote", level: 0)]
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), frontmostBundleID: "com.apple.Terminal"), s, timeZone: utc), Decision(level: 1, reason: .app("Terminal")))
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), frontmostBundleID: "com.apple.iWork.Keynote"), s, timeZone: utc).level, 0)
        // a hand-picked level wins for its override window, then the rule is back
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), frontmostBundleID: "com.apple.Terminal", manualOverrideUntil: at(12, 30)), s, timeZone: utc), Decision(level: 0.3, reason: .manualOverride))
        XCTAssertEqual(Engine.decide(Inputs(now: at(12, 31), frontmostBundleID: "com.apple.Terminal", manualOverrideUntil: at(12, 30)), s, timeZone: utc).reason, .app("Terminal"))
        s.appRulesEnabled = false
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), frontmostBundleID: "com.apple.Terminal"), s, timeZone: utc).reason, .manual)
    }

    func testFixedSchedule() {
        var s = XactoSettings(); s.scheduleMode = .fixedTimes; s.windowFrom = ClockTime(23); s.windowTo = ClockTime(7); s.scheduleEffect = .offDuringWindow
        XCTAssertEqual(Engine.decide(Inputs(now: at(23, 30)), s, timeZone: utc).reason, .schedule)
        XCTAssertEqual(Engine.decide(Inputs(now: at(3)), s, timeZone: utc).reason, .schedule)
        XCTAssertEqual(Engine.decide(Inputs(now: at(7)), s, timeZone: utc).reason, .manual)
        s.scheduleEffect = .onlyDuringWindow
        XCTAssertEqual(Engine.decide(Inputs(now: at(12)), s, timeZone: utc).reason, .schedule)
        XCTAssertEqual(Engine.decide(Inputs(now: at(1)), s, timeZone: utc).reason, .manual)
    }

    func testFollowDisplayAndAppleAuto() {
        var s = XactoSettings(); s.baseLevel = 0.8; s.followDisplay = true
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), displayBrightness: 0.9), s, timeZone: utc), Decision(level: 0, reason: .followDisplay))
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), displayBrightness: 0), s, timeZone: utc).level, 0.8)
        let mid = Engine.decide(Inputs(now: at(12), displayBrightness: 0.4), s, timeZone: utc).level
        XCTAssertTrue(mid > 0 && mid < 0.8, "\(mid)")
        XCTAssertEqual(Engine.decide(Inputs(now: at(12)), s, timeZone: utc).reason, .manual)   // display unreadable
        s.useAppleAutoBrightness = true
        XCTAssertEqual(Engine.decide(Inputs(now: at(12), displayBrightness: 0.4), s, timeZone: utc), Decision(level: 0.8, reason: .appleAuto, handToApple: true))
    }

    func testFadeSteps() {
        let f = Engine.fadeSteps(from: 0, to: 1, ms: 320)
        XCTAssertEqual(f.count, 20)
        XCTAssertEqual(f.last!, 1, accuracy: 1e-9)
        XCTAssertEqual(f, f.sorted())
        XCTAssertEqual(Engine.fadeSteps(from: 0.5, to: 0.5, ms: 300), [0.5])
        XCTAssertEqual(Engine.fadeSteps(from: 0, to: 1, ms: 0), [1])
    }

    func testPresets() {
        let s = XactoSettings()
        XCTAssertEqual(s.preset(after: 0.5, up: true), 0.75)
        XCTAssertEqual(s.preset(after: 0.5, up: false), 0.25)
        XCTAssertEqual(s.preset(after: 1, up: true), 1)
        XCTAssertEqual(s.preset(after: 0, up: false), 0)
        XCTAssertEqual(s.preset(after: 0.6, up: false), 0.5)
    }

    func testSettingsRoundTripAndDefaults() {
        var s = XactoSettings(); s.appRules = [AppRule(bundleID: "a.b", name: "AB", level: 0.2)]; s.scheduleMode = .sunsetToSunrise
        XCTAssertEqual(XactoSettings.decode(s.encoded()), s)
        XCTAssertEqual(XactoSettings.decode(Data("junk".utf8)), XactoSettings())
        XCTAssertEqual(XactoSettings.decode(nil), XactoSettings())
    }
}

final class ScheduleTests: XCTestCase {
    func testWindowWrap() {
        XCTAssertTrue(Schedule.inWindow(23 * 60, from: 22 * 60, to: 6 * 60))
        XCTAssertTrue(Schedule.inWindow(5 * 60, from: 22 * 60, to: 6 * 60))
        XCTAssertFalse(Schedule.inWindow(12 * 60, from: 22 * 60, to: 6 * 60))
        XCTAssertTrue(Schedule.inWindow(9 * 60, from: 8 * 60, to: 18 * 60))
        XCTAssertFalse(Schedule.inWindow(18 * 60, from: 8 * 60, to: 18 * 60))
        XCTAssertFalse(Schedule.inWindow(100, from: 100, to: 100))
    }

    func testClockTimeNormalizes() {
        XCTAssertEqual(ClockTime(25, 0).minutes, 60)
        XCTAssertEqual(ClockTime(minutes: -30).minutes, 1410)
    }

    func testSunTimesKansasCityDecember() {
        // Kansas City (39.10 N, 94.58 W), Dec 25, CST: sunrise ≈ 7:35, sunset ≈ 16:59 (NOAA tables)
        let tz = TimeZone(identifier: "America/Chicago")!
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 25; c.hour = 12
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let r = SunTimes.compute(date: cal.date(from: c)!, latitude: 39.10, longitude: -94.58, timeZone: tz)!
        XCTAssertEqual(Double(r.sunriseMinutes), 7 * 60 + 35, accuracy: 6)
        XCTAssertEqual(Double(r.sunsetMinutes), 16 * 60 + 59, accuracy: 6)
    }

    func testSunTimesPolarNight() {
        let tz = TimeZone(identifier: "UTC")!
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 21; c.hour = 12
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        XCTAssertNil(SunTimes.compute(date: cal.date(from: c)!, latitude: 78.2, longitude: 15.6, timeZone: tz))   // Svalbard
    }

    func testDaylightScheduleTurnsOffByDay() {
        var s = XactoSettings(); s.scheduleMode = .sunsetToSunrise; s.scheduleEffect = .offDuringWindow; s.latitude = 39.10; s.longitude = -94.58
        let tz = TimeZone(identifier: "America/Chicago")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 25
        c.hour = 12; XCTAssertTrue(Schedule.forcesOff(at: cal.date(from: c)!, settings: s, timeZone: tz))
        c.hour = 21; XCTAssertFalse(Schedule.forcesOff(at: cal.date(from: c)!, settings: s, timeZone: tz))
    }
}
