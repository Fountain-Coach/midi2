/// Data of a MIDI-CI ACK (`0x7D`) or NAK (`0x7F`) message, Version 2 layout.
///
/// M2-101-UM v1.2 §5.10–5.11, Tables 13–16. Whether it is an ACK or a NAK is
/// given by the envelope's Sub-ID#2. Wire layout after the Destination MUID:
///
/// | Bytes | Field |
/// |---|---|
/// | 1 | Original Transaction Sub-ID#2 Classification |
/// | 1 | Status Code |
/// | 1 | Status Data |
/// | 5 | Details for each Sub-ID Classification |
/// | 2 | Message Length (LSB first, 14-bit) |
/// | ml | Message Text (7-bit ASCII, JSON `\u` escapes for other characters) |
///
/// A Version 1 NAK carries no data and parses as ``MidiCiBody/raw(_:)``.
public struct MidiCiAckNakBody: Equatable, Sendable {
    public static let fixedLength = 10

    public var originalSubId2: UInt8
    public var statusCode: UInt8
    public var statusData: UInt8
    /// Exactly five bytes (Profile ID, or PE Stream Id + Chunk number).
    public var details: [UInt8]
    /// Message text. Non-ASCII characters are written as JSON `\uXXXX`
    /// escapes (§5.10.4); received text is kept verbatim.
    public var message: String

    public init(originalSubId2: UInt8,
                statusCode: UInt8,
                statusData: UInt8 = 0,
                details: [UInt8] = [0, 0, 0, 0, 0],
                message: String = "") {
        self.originalSubId2 = originalSubId2
        self.statusCode = statusCode
        self.statusData = statusData
        self.details = details
        self.message = message
    }

    /// Message Text bytes as sent on the wire.
    public var messageBytes: [UInt8] {
        var out: [UInt8] = []
        for scalar in message.unicodeScalars {
            if scalar.isASCII {
                out.append(UInt8(scalar.value))
            } else {
                for unit in String(scalar).utf16 {
                    let hex = String(unit, radix: 16)
                    out += Array("\\u".utf8) + Array(String(repeating: "0", count: 4 - hex.count).utf8) + Array(hex.utf8)
                }
            }
        }
        return out
    }

    public func validate() throws {
        try MidiCiEncoding.require7Bit([originalSubId2, statusCode, statusData], "ackNak field")
        guard details.count == 5 else { throw MIDIError.malformedPacket("ackNak details must be 5 bytes") }
        try MidiCiEncoding.require7Bit(details, "ackNak details")
        try MidiCiEncoding.require(UInt64(messageBytes.count), fitsIn: 14, "ackNak message length")
    }

    public func sysEx7Bytes() -> [UInt8] {
        let text = messageBytes
        return [originalSubId2 & 0x7F, statusCode & 0x7F, statusData & 0x7F]
            + details.map { $0 & 0x7F }
            + MidiCiEncoding.encode14LE(UInt16(truncatingIfNeeded: text.count))
            + text
    }

    public func sysEx8Bytes() -> [UInt8] { sysEx7Bytes() }

    /// Parse; returns `nil` unless the bytes exactly match the Version 2 layout.
    public init?(sysEx7Bytes bytes: [UInt8]) {
        guard bytes.count >= Self.fixedLength, bytes.allSatisfy({ $0 <= 0x7F }) else { return nil }
        let length = Int(MidiCiEncoding.decode14LE(bytes[8..<10]))
        guard bytes.count == Self.fixedLength + length else { return nil }
        self.init(originalSubId2: bytes[0],
                  statusCode: bytes[1],
                  statusData: bytes[2],
                  details: Array(bytes[3..<8]),
                  message: String(decoding: bytes[10...], as: UTF8.self))
    }

    public init?(sysEx8Bytes bytes: [UInt8]) { self.init(sysEx7Bytes: bytes) }
}
