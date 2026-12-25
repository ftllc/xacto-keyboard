import Carbon.HIToolbox
import XactoKit

/// System-wide hotkeys through Carbon's RegisterEventHotKey: no Accessibility permission needed.
final class Hotkeys {
    enum Action: UInt32, CaseIterable {
        case brighter = 1, dimmer, toggle

        var keyCode: UInt32 {
            switch self {
            case .brighter: UInt32(kVK_UpArrow)
            case .dimmer: UInt32(kVK_DownArrow)
            case .toggle: UInt32(kVK_ANSI_0)
            }
        }
        var keyLabel: String {
            switch self {
            case .brighter: "↑"
            case .dimmer: "↓"
            case .toggle: "0"
            }
        }
        var label: String {
            switch self {
            case .brighter: "Brighter (next preset)"
            case .dimmer: "Dimmer (previous preset)"
            case .toggle: "Off / back on"
            }
        }
    }

    nonisolated(unsafe) static var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef] = []
    private var eventHandler: EventHandlerRef?

    static func carbonModifiers(_ m: HotkeyModifiers) -> UInt32 {
        switch m {
        case .controlOption: UInt32(controlKey | optionKey)
        case .controlOptionCommand: UInt32(controlKey | optionKey | cmdKey)
        case .shiftCommand: UInt32(shiftKey | cmdKey)
        case .optionCommand: UInt32(optionKey | cmdKey)
        }
    }

    func install() {
        guard eventHandler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            let err = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                        MemoryLayout<EventHotKeyID>.size, nil, &id)
            if err == noErr { DispatchQueue.main.async { Hotkeys.handlers[id.id]?() } }
            return noErr
        }, 1, &spec, nil, &eventHandler)
    }

    func register(_ modifiers: HotkeyModifiers, actions: [Action: () -> Void]) {
        unregisterAll()
        install()
        for (action, fn) in actions {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: OSType(0x5841_4354), id: action.rawValue)   // 'XACT'
            if RegisterEventHotKey(action.keyCode, Hotkeys.carbonModifiers(modifiers), id, GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
                refs.append(ref)
                Hotkeys.handlers[action.rawValue] = fn
            }
        }
    }

    func unregisterAll() {
        refs.forEach { UnregisterEventHotKey($0) }
        refs.removeAll()
        Hotkeys.handlers.removeAll()
    }
}
