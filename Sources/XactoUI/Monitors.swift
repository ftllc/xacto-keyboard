import AppKit
import CoreGraphics
import IOKit.ps

/// Reads the system state the rules need. Each read is cheap; the model samples once a second.
public enum Monitors {
    /// Seconds since the last keyboard, mouse or trackpad input.
    public static func idleSeconds() -> Double {
        guard let any = CGEventType(rawValue: UInt32.max) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: any)
    }

    /// (on battery, percent) for the internal battery, or (false, nil) on a desktop.
    public static func battery() -> (onBattery: Bool, percent: Int?) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return (false, nil) }
        for src in list {
            guard let d = IOPSGetPowerSourceDescription(info, src)?.takeUnretainedValue() as? [String: Any],
                  (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }
            let cur = d[kIOPSCurrentCapacityKey] as? Int ?? 0, max = d[kIOPSMaxCapacityKey] as? Int ?? 100
            let onBattery = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSBatteryPowerValue
            return (onBattery, max > 0 ? Int((Double(cur) / Double(max) * 100).rounded()) : nil)
        }
        return (false, nil)
    }

    private typealias GetBrightnessFn = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private static let getBrightness: GetBrightnessFn? = {
        guard let h = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW),
              let sym = dlsym(h, "DisplayServicesGetBrightness") else { return nil }
        return unsafeBitCast(sym, to: GetBrightnessFn.self)
    }()

    /// The built-in display's brightness, 0…1 (private DisplayServices, as Lunar and MonitorControl read it), or nil.
    public static func displayBrightness() -> Double? {
        guard let f = getBrightness else { return nil }
        var b: Float = -1
        let id = CGMainDisplayID()
        guard CGDisplayIsBuiltin(id) != 0, f(id, &b) == 0, b >= 0 else { return nil }
        return Double(min(1, b))
    }

    public static var displayBrightnessReadable: Bool { displayBrightness() != nil }
}
