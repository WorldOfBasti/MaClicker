import AppKit
import Sauce

struct ActivationKey {
    private static let supported: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
    private let key: Key
    private let physicalKey: CGKeyCode?
    let modifiers: NSEvent.ModifierFlags

    init?(event: NSEvent, keyForCode: (Int) -> Key? = Sauce.shared.key(for:)) {
        guard let key = keyForCode(Int(event.keyCode)), key != .escape else { return nil }
        self.key = key
        // Only A–Z have single-letter names in Sauce. Keep symbols and keypad keys in place.
        physicalKey = key.rawValue.count == 1 ? nil : event.keyCode
        modifiers = event.modifierFlags.intersection(Self.supported)
    }

    init?(defaults: UserDefaults = .standard) {
        // Zero is a valid key code (A).
        guard let code = defaults.object(forKey: "ActivationKey") as? Int,
              let key = Key(QWERTYKeyCode: code), key != .escape else { return nil }
        self.key = key
        physicalKey = defaults.object(forKey: "ActivationPhysicalKey") as? CGKeyCode
        let flags = UInt(bitPattern: defaults.integer(forKey: "ActivationModifiers"))
        modifiers = NSEvent.ModifierFlags(rawValue: flags).intersection(Self.supported)
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(physicalKey, forKey: "ActivationPhysicalKey")
        defaults.set(Int(key.QWERTYKeyCode), forKey: "ActivationKey")
        defaults.set(Int(modifiers.rawValue), forKey: "ActivationModifiers")
    }

    func matches(_ event: NSEvent, keyForCode: (Int) -> Key? = Sauce.shared.key(for:)) -> Bool {
        guard modifiers == event.modifierFlags.intersection(Self.supported) else { return false }
        if let physicalKey = physicalKey { return physicalKey == event.keyCode }
        // Older shortcuts and letters follow the keyboard layout.
        return keyForCode(Int(event.keyCode)) == key
    }

    var title: String {
        var symbols = ""
        if modifiers.contains(.control) { symbols += "⌃" }
        if modifiers.contains(.option) { symbols += "⌥" }
        if modifiers.contains(.shift) { symbols += "⇧" }
        if modifiers.contains(.command) { symbols += "⌘" }

        let code = physicalKey ?? Sauce.shared.keyCode(for: key)
        let character = Sauce.shared.character(for: Int(code), cocoaModifiers: []) ?? ""
        if character.isEmpty { return symbols + key.rawValue }
        let uppercase = character.uppercased()
        return symbols + (uppercase.count == 1 ? uppercase : character)
    }
}
