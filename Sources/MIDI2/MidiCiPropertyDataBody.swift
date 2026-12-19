/// Data of Inquiry/Reply Property Exchange Capabilities (`0x30`/`0x31`).
///
/// M2-101-UM v1.2 §8.5–8.6, Tables 30–32: one byte Number of Simultaneous
/// Property Exchange Requests Supported, then (Version 2) PE Major and Minor
/// Version.
public struct MidiCiPECapabilitiesBody: Equatable, Sendable {
    public var simultaneousRequests: UInt8
    /// Property Exchange Major Version (Version 2). `nil` for a Version 1 message.
    public var majorVersion: UInt8?
    /// Property Exchange Minor Version (Version 2). Present iff `majorVersion` is.
    public var minorVersion: UInt8?

    public init(simultaneousRequests: UInt8, majorVersion: UInt8? = 0, minorVersion: UInt8? = 0) {
        self.simultaneousRequests = simultaneousRequests
        self.majorVersion = majorVersion
        self.minorVersion = minorVersion
    }

    public func validate() throws {
        guard (majorVersion == nil) == (minorVersion == nil) else {
            throw MIDIError.malformedPacket("PE major and minor version must both be present or absent")
        }
        try MidiCiEncoding.require7Bit([simultaneousRequests, majorVersion ?? 0, minorVersion ?? 0], "PE capabilities field")
    }

    public func sysEx7Bytes() -> [UInt8] {
        var bytes = [simultaneousRequests & 0x7F]
        if let majorVersion, let minorVersion { bytes += [majorVersion & 0x7F, minorVersion & 0x7F] }
        return bytes
    }

    /// Parse; accepts exactly 1 (Version 1) or 3 (Version 2) bytes.
    public init?(sysEx7Bytes bytes: [UInt8]) {
        guard bytes.count == 1 || bytes.count == 3, bytes.allSatisfy({ $0 <= 0x7F }) else { return nil }
        self.init(simultaneousRequests: bytes[0], majorVersion: bytes[safe: 1], minorVersion: bytes[safe: 2])
    }
}

/// Data of the Property Exchange data messages: Inquiry/Reply Get (`0x34`/`0x35`),
/// Set (`0x36`/`0x37`), Subscription (`0x38`/`0x39`) and Notify (`0x3F`).
///
/// M2-101-UM v1.2 §8.7–8.11, Tables 33–39. Wire layout after the Destination MUID:
///
/// | Bytes | Field |
/// |---|---|
/// | 1 | Request ID |
/// | 2 | Length of Following Header Data (LSB first, 14-bit) |
/// | nn | Header Data |
/// | 2 | Number of Chunks in Message (LSB first; 0 = unknown) |
/// | 2 | Number of This Chunk (LSB first; starts at 1) |
/// | 2 | Length of Following Property Data (LSB first, 14-bit) |
/// | nn | Property Data |
public struct MidiCiPropertyDataBody: Equatable, Sendable {
    public var requestId: UInt8
    /// Header Data (JSON text, first chunk only).
    public var header: [UInt8]
    public var numberOfChunks: UInt16
    public var chunkNumber: UInt16
    public var propertyData: [UInt8]

    public init(requestId: UInt8,
                header: [UInt8],
                numberOfChunks: UInt16 = 1,
                chunkNumber: UInt16 = 1,
                propertyData: [UInt8] = []) {
        self.requestId = requestId
        self.header = header
        self.numberOfChunks = numberOfChunks
        self.chunkNumber = chunkNumber
        self.propertyData = propertyData
    }

    /// Convenience for a JSON header given as text.
    public init(requestId: UInt8,
                headerJSON: String,
                numberOfChunks: UInt16 = 1,
                chunkNumber: UInt16 = 1,
                propertyData: [UInt8] = []) {
        self.init(requestId: requestId, header: Array(headerJSON.utf8),
                  numberOfChunks: numberOfChunks, chunkNumber: chunkNumber, propertyData: propertyData)
    }

    public func validate() throws {
        try MidiCiEncoding.require(UInt64(requestId), fitsIn: 7, "requestId")
        try MidiCiEncoding.require(UInt64(header.count), fitsIn: 14, "header length")
        try MidiCiEncoding.require(UInt64(numberOfChunks), fitsIn: 14, "numberOfChunks")
        try MidiCiEncoding.require(UInt64(chunkNumber), fitsIn: 14, "chunkNumber")
        try MidiCiEncoding.require(UInt64(propertyData.count), fitsIn: 14, "property data length")
        try MidiCiEncoding.require7Bit(header, "header byte")
        try MidiCiEncoding.require7Bit(propertyData, "property data byte")
    }

    public func sysEx7Bytes() -> [UInt8] {
        [requestId & 0x7F]
            + MidiCiEncoding.encode14LE(UInt16(truncatingIfNeeded: header.count))
            + header.map { $0 & 0x7F }
            + MidiCiEncoding.encode14LE(numberOfChunks)
            + MidiCiEncoding.encode14LE(chunkNumber)
            + MidiCiEncoding.encode14LE(UInt16(truncatingIfNeeded: propertyData.count))
            + propertyData.map { $0 & 0x7F }
    }

    /// Parse; returns `nil` unless the declared lengths exactly cover the bytes.
    public init?(sysEx7Bytes bytes: [UInt8]) {
        guard bytes.count >= 9, bytes.allSatisfy({ $0 <= 0x7F }) else { return nil }
        let headerLength = Int(MidiCiEncoding.decode14LE(bytes[1..<3]))
        let afterHeader = 3 + headerLength
        guard bytes.count >= afterHeader + 6 else { return nil }
        let dataLength = Int(MidiCiEncoding.decode14LE(bytes[(afterHeader + 4)..<(afterHeader + 6)]))
        guard bytes.count == afterHeader + 6 + dataLength else { return nil }
        self.init(requestId: bytes[0],
                  header: Array(bytes[3..<afterHeader]),
                  numberOfChunks: MidiCiEncoding.decode14LE(bytes[afterHeader..<(afterHeader + 2)]),
                  chunkNumber: MidiCiEncoding.decode14LE(bytes[(afterHeader + 2)..<(afterHeader + 4)]),
                  propertyData: Array(bytes[(afterHeader + 6)...]))
    }
}
