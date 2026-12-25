import Foundation

public enum Schedule {
    /// True when `minute` (minutes after midnight) is inside [from, to), wrapping past midnight when from > to.
    public static func inWindow(_ minute: Int, from: Int, to: Int) -> Bool {
        if from == to { return false }
        return from < to ? (minute >= from && minute < to) : (minute >= from || minute < to)
    }

    /// The day window (sunrise…sunset, or the fixed times) for `date`, in minutes after local midnight.
    public static func window(for date: Date, settings s: XactoSettings, timeZone: TimeZone = .current) -> (from: Int, to: Int)? {
        switch s.scheduleMode {
        case .off:
            return nil
        case .fixedTimes:
            return (s.windowFrom.minutes, s.windowTo.minutes)
        case .sunsetToSunrise:
            guard let t = SunTimes.compute(date: date, latitude: s.latitude, longitude: s.longitude, timeZone: timeZone) else { return nil }
            return (t.sunriseMinutes, t.sunsetMinutes)
        }
    }

    /// Whether the schedule forces the backlight off right now.
    public static func forcesOff(at date: Date, settings s: XactoSettings, timeZone: TimeZone = .current) -> Bool {
        guard let w = window(for: date, settings: s, timeZone: timeZone) else { return false }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.hour, .minute], from: date)
        let inside = inWindow((c.hour ?? 0) * 60 + (c.minute ?? 0), from: w.from, to: w.to)
        // For sunrise…sunset the window is daytime: "off in this window" means off by day.
        return s.scheduleEffect == .offDuringWindow ? inside : !inside
    }
}

/// Sunrise and sunset from the NOAA solar calculator equations (accurate to about a minute between ±65° latitude).
public enum SunTimes {
    public struct Result: Equatable, Sendable {
        public var sunriseMinutes: Int
        public var sunsetMinutes: Int
    }

    public static func compute(date: Date, latitude: Double, longitude: Double, timeZone: TimeZone) -> Result? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        guard let dayOfYear = cal.ordinality(of: .day, in: .year, for: date) else { return nil }
        let tzHours = Double(timeZone.secondsFromGMT(for: date)) / 3600
        let rad = Double.pi / 180
        let gamma = 2 * Double.pi / 365 * (Double(dayOfYear) - 1)
        let eqTime = 229.18 * (0.000075 + 0.001868 * cos(gamma) - 0.032077 * sin(gamma) - 0.014615 * cos(2 * gamma) - 0.040849 * sin(2 * gamma))
        let decl = 0.006918 - 0.399912 * cos(gamma) + 0.070257 * sin(gamma) - 0.006758 * cos(2 * gamma) + 0.000907 * sin(2 * gamma)
            - 0.002697 * cos(3 * gamma) + 0.00148 * sin(3 * gamma)
        let lat = latitude * rad
        let cosHA = cos(90.833 * rad) / (cos(lat) * cos(decl)) - tan(lat) * tan(decl)
        guard cosHA >= -1, cosHA <= 1 else { return nil }   // polar day or night
        let ha = acos(cosHA) / rad
        let sunriseUTC = 720 - 4 * (longitude + ha) - eqTime
        let sunsetUTC = 720 - 4 * (longitude - ha) - eqTime
        func local(_ m: Double) -> Int { ((Int((m + tzHours * 60).rounded()) % 1440) + 1440) % 1440 }
        return Result(sunriseMinutes: local(sunriseUTC), sunsetMinutes: local(sunsetUTC))
    }
}
