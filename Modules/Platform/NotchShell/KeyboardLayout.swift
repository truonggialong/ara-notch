import Carbon.HIToolbox
import Foundation

/// Which key types a letter in the keyboard layout in use. An app reads ⌘V by the letter, not by
/// where the key is: on a Dvorak keyboard the key that is V on others is K, and ⌘K is not a paste.
@MainActor
public enum KeyboardLayout {
    /// The key that, held with Command, gives this letter in the layout in use now; the key it has
    /// on an American keyboard when the layout has no such letter or cannot be read.
    public static func keyCode(for letter: Character, else standard: UInt16) -> UInt16 {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue() else { return standard }
        return keyCode(for: letter, in: source) ?? standard
    }

    /// The key in a given layout; nil when it has none.
    static func keyCode(for letter: Character, in source: TISInputSource) -> UInt16? {
        guard let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        // Command is asked about, not the bare key: some layouts go back to QWERTY while it is held.
        let command = UInt32((cmdKey >> 8) & 0xFF)
        return data.withUnsafeBytes { bytes -> UInt16? in
            guard let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return nil }
            return (UInt16(0)..<128).first { code in
                var deadKeys: UInt32 = 0
                var length = 0
                var characters = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(
                    layout, code, UInt16(kUCKeyActionDown), command, UInt32(LMGetKbdType()),
                    OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, characters.count, &length, &characters)
                return status == noErr && length > 0
                    && String(utf16CodeUnits: characters, count: length).lowercased() == String(letter).lowercased()
            }
        }
    }
}
