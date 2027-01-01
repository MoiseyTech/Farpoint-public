import Carbon

/// One shortcut that works in every app: Control-Option-T. It needs no permission.
final class Hotkey {
    private let action: () -> Void
    private var hotkey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init(action: @escaping () -> Void) {
        self.action = action
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            Unmanaged<Hotkey>.fromOpaque(context!).takeUnretainedValue().action()
            return noErr
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), &handler)
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_T), UInt32(controlKey | optionKey),
            EventHotKeyID(signature: OSType(0x534D_5454), id: 1), GetApplicationEventTarget(), 0, &hotkey)
        if status != noErr { NSLog("Farpoint could not register its shortcut: \(status)") }
    }

    deinit {
        if let hotkey { UnregisterEventHotKey(hotkey) }
        if let handler { RemoveEventHandler(handler) }
    }
}
