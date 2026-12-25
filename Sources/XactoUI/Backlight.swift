import Foundation
import ObjectiveC

/// The MacBook keyboard backlight, through CoreBrightness's private `KeyboardBrightnessClient`.
///
/// Apple has no public API for this. Like Lunar (alin23/Lunar, Headers/KeyboardBrightnessClient.h) and BetterOSD
/// (zmlabs/better-osd, Services/KeyboardBrightnessClient.swift), we load the class at runtime, check each selector with
/// `responds(to:)` before calling it, and find the built-in keyboard with `copyKeyboardBacklightIDs` + `isKeyboardBuiltIn:`.
/// If anything is missing (a Mac without a backlit keyboard, a future macOS that renames the class), `available` is
/// false and `unavailableReason` says why; the app keeps running and says so instead of crashing.
public final class Backlight {
    public static let shared = Backlight()

    public private(set) var available = false
    public private(set) var unavailableReason: String?
    public private(set) var ambientSensor = false

    private var client: NSObject?
    private var keyboardID: UInt64 = 1

    private typealias GetFn = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias SetFn = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool
    private typealias SetFadeFn = @convention(c) (AnyObject, Selector, Float, Int32, Bool, UInt64) -> Void
    private typealias IDBoolFn = @convention(c) (AnyObject, Selector, UInt64) -> Bool
    private typealias EnableFn = @convention(c) (AnyObject, Selector, Bool, UInt64) -> Bool
    private typealias CopyIDsFn = @convention(c) (AnyObject, Selector) -> NSArray?

    private let selGet = NSSelectorFromString("brightnessForKeyboard:")
    private let selSet = NSSelectorFromString("setBrightness:forKeyboard:")
    private let selSetFade = NSSelectorFromString("setBrightness:fadeSpeed:commit:forKeyboard:")
    private let selIDs = NSSelectorFromString("copyKeyboardBacklightIDs")
    private let selBuiltIn = NSSelectorFromString("isKeyboardBuiltIn:")
    private let selAmbient = NSSelectorFromString("isAmbientFeatureAvailableOnKeyboard:")
    private let selAutoOn = NSSelectorFromString("isAutoBrightnessEnabledForKeyboard:")
    private let selAutoSet = NSSelectorFromString("enableAutoBrightness:forKeyboard:")

    private init() {
        _ = dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW)
        guard let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else {
            unavailableReason = "This version of macOS doesn't offer keyboard backlight control to apps."
            return
        }
        let c = cls.init()
        guard c.responds(to: selGet), c.responds(to: selSet) || c.responds(to: selSetFade) else {
            unavailableReason = "This version of macOS changed how the keyboard backlight works. An update to Xacto Keyboard will be needed."
            return
        }
        client = c
        if c.responds(to: selIDs), let ids = call(selIDs, as: CopyIDsFn.self)?(c, selIDs) as? [NSNumber], !ids.isEmpty {
            let builtIn = c.responds(to: selBuiltIn) ? ids.first { call(selBuiltIn, as: IDBoolFn.self)?(c, selBuiltIn, $0.uint64Value) ?? false } : nil
            keyboardID = (builtIn ?? ids[0]).uint64Value
        } else {
            unavailableReason = "No backlit keyboard found. Xacto Keyboard works with a MacBook's built-in keyboard."
            return
        }
        guard (call(selGet, as: GetFn.self)?(c, selGet, keyboardID) ?? -1) >= 0 else {
            unavailableReason = "No backlit keyboard found. Xacto Keyboard works with a MacBook's built-in keyboard."
            return
        }
        if c.responds(to: selAmbient) { ambientSensor = call(selAmbient, as: IDBoolFn.self)?(c, selAmbient, keyboardID) ?? false }
        available = true
    }

    private func call<T>(_ sel: Selector, as: T.Type) -> T? {
        guard let c = client ?? (NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type).map({ $0.init() }),
              let imp = class_getMethodImplementation(type(of: c), sel) else { return nil }
        return unsafeBitCast(imp, to: T.self)
    }

    /// The current level, 0…1, or nil when it can't be read.
    public func level() -> Double? {
        guard available, let c = client, let f = call(selGet, as: GetFn.self) else { return nil }
        let v = f(c, selGet, keyboardID)
        return v < 0 ? nil : Double(min(1, max(0, v)))
    }

    /// Sets the level. Uses macOS's own fade when it has one (smooth, no timer of ours); returns false if it couldn't.
    @discardableResult
    public func set(_ level: Double, fadeMilliseconds: Int) -> Bool {
        guard available, let c = client else { return false }
        let v = Float(min(1, max(0, level)))
        if fadeMilliseconds > 0, c.responds(to: selSetFade), let f = call(selSetFade, as: SetFadeFn.self) {
            f(c, selSetFade, v, Int32(fadeMilliseconds), true, keyboardID)
            return true
        }
        guard c.responds(to: selSet), let f = call(selSet, as: SetFn.self) else { return false }
        return f(c, selSet, v, keyboardID)
    }

    public var hasNativeFade: Bool { client?.responds(to: selSetFade) ?? false }

    /// Apple's own ambient-light auto-brightness for the keyboard (where the Mac has the sensor).
    public func appleAuto() -> Bool? {
        guard available, let c = client, c.responds(to: selAutoOn), let f = call(selAutoOn, as: IDBoolFn.self) else { return nil }
        return f(c, selAutoOn, keyboardID)
    }

    @discardableResult
    public func setAppleAuto(_ on: Bool) -> Bool {
        guard available, let c = client, c.responds(to: selAutoSet), let f = call(selAutoSet, as: EnableFn.self) else { return false }
        return f(c, selAutoSet, on, keyboardID)
    }
}
