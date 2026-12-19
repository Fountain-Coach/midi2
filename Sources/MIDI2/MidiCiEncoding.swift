import Foundation

enum MidiCiEncoding {
    // MARK: - MIDI-CI wire helpers (7-bit bytes, LSB first)
    //
    // M2-101-UM v1.2 §5.2.1, Table 5: "Multibyte fields are generally LSB
    // First". Every MIDI-CI wire byte carries 7 bits, so a 2-byte field holds
    // 14 bits and a 4-byte field (MUID, Max SysEx Size) holds 28 bits.

    static func encode14LE(_ value: UInt16) -> [UInt8] {
        [UInt8(value & 0x7F), UInt8((value >> 7) & 0x7F)]
    }

    static func decode14LE(_ bytes: ArraySlice<UInt8>) -> UInt16 {
        let i = bytes.startIndex
        return UInt16(bytes[i] & 0x7F) | UInt16(bytes[i + 1] & 0x7F) << 7
    }

    static func encode28LE(_ value: UInt32) -> [UInt8] {
        [
            UInt8(value & 0x7F),
            UInt8((value >> 7) & 0x7F),
            UInt8((value >> 14) & 0x7F),
            UInt8((value >> 21) & 0x7F)
        ]
    }

    static func decode28LE(_ bytes: ArraySlice<UInt8>) -> UInt32 {
        let i = bytes.startIndex
        return UInt32(bytes[i] & 0x7F) |
               UInt32(bytes[i + 1] & 0x7F) << 7 |
               UInt32(bytes[i + 2] & 0x7F) << 14 |
               UInt32(bytes[i + 3] & 0x7F) << 21
    }

    static func require(_ value: UInt64, fitsIn bits: UInt64, _ name: String) throws {
        let max: UInt64 = (1 << bits) - 1
        guard value <= max else {
            throw MIDIError.valueOutOfRange(name: name, value: value, range: 0...max)
        }
    }

    static func require7Bit(_ bytes: [UInt8], _ name: String) throws {
        if let bad = bytes.first(where: { $0 > 0x7F }) {
            throw MIDIError.valueOutOfRange(name: name, value: UInt64(bad), range: 0...0x7F)
        }
    }

    // MARK: - Legacy 7-bit helpers (MSB first; used by non-wire session bodies)
    static func encodeUInt16To7Bit(_ value: UInt16) -> [UInt8] {
        [UInt8((value >> 7) & 0x7F), UInt8(value & 0x7F)]
    }

    static func decodeUInt16From7Bit(_ bytes: ArraySlice<UInt8>) -> UInt16 {
        UInt16(bytes[bytes.startIndex]) << 7 | UInt16(bytes[bytes.startIndex + 1])
    }

    static func encodeUInt32To7Bit(_ value: UInt32) -> [UInt8] {
        [
            UInt8((value >> 21) & 0x7F),
            UInt8((value >> 14) & 0x7F),
            UInt8((value >> 7) & 0x7F),
            UInt8(value & 0x7F)
        ]
    }

    static func decodeUInt32From7Bit(_ bytes: ArraySlice<UInt8>) -> UInt32 {
        let i = bytes.startIndex
        return (UInt32(bytes[i]) << 21) |
               (UInt32(bytes[i + 1]) << 14) |
               (UInt32(bytes[i + 2]) << 7) |
               UInt32(bytes[i + 3])
    }

    // MARK: - 8-bit helpers
    static func encodeUInt16To8Bit(_ value: UInt16) -> [UInt8] {
        [UInt8((value >> 8) & 0xFF), UInt8(value & 0xFF)]
    }

    static func decodeUInt16From8Bit(_ bytes: ArraySlice<UInt8>) -> UInt16 {
        let i = bytes.startIndex
        return UInt16(bytes[i]) << 8 | UInt16(bytes[i + 1])
    }

    static func encodeUInt32To8Bit(_ value: UInt32) -> [UInt8] {
        [
            UInt8((value >> 24) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8(value & 0xFF)
        ]
    }

    static func decodeUInt32From8Bit(_ bytes: ArraySlice<UInt8>) -> UInt32 {
        let i = bytes.startIndex
        return (UInt32(bytes[i]) << 24) |
               (UInt32(bytes[i + 1]) << 16) |
               (UInt32(bytes[i + 2]) << 8) |
               UInt32(bytes[i + 3])
    }
}
