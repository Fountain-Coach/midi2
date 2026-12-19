/// Data of MIDI-CI Discovery (`0x70`) and Reply to Discovery (`0x71`).
///
/// M2-101-UM v1.2 §5.5–5.6, Tables 6–8. The Source and Destination MUIDs are
/// part of the common header and live on ``MidiCiEnvelope``. Wire layout:
///
/// | Bytes | Field |
/// |---|---|
/// | 3 | Device Manufacturer (SysEx ID; 1-byte IDs as `ID 00 00`) |
/// | 2 | Device Family (LSB first, 14-bit) |
/// | 2 | Device Family Model Number (LSB first, 14-bit) |
/// | 4 | Software Revision Level |
/// | 1 | Capability Inquiry Category Supported (bitmap) |
/// | 4 | Receivable Maximum SysEx Message Size (LSB first, 28-bit) |
/// | 1 | Output Path Id (Version 2) |
/// | 1 | Function Block (Version 2, Reply only; `0x7F` = none) |
public struct MidiCiDiscoveryBody: Equatable, Sendable {
    /// Byte count of the Version 1 data.
    public static let version1Length = 16

    /// Manufacturer SysEx ID: one byte (`0x01–0x7F`) or three bytes starting with `0x00`.
    public var manufacturerId: [UInt8]
    /// Device family code (14-bit).
    public var deviceFamily: UInt16
    /// Device family model number (14-bit).
    public var deviceModel: UInt16
    /// Software revision level: the four device-specific wire bytes packed
    /// LSB first, 7 bits each (byte 0 = bits 0–6).
    public var softwareRev: UInt32

    /// Capability Inquiry Category Supported bitmap (Table 7).
    public struct Categories: Equatable, Sendable {
        public static let profilesBit: UInt8 = 1 << 2
        public static let propertyExchangeBit: UInt8 = 1 << 3
        public static let processInquiryBit: UInt8 = 1 << 4

        /// The raw 7-bit bitmap, including reserved and deprecated bits.
        public var rawValue: UInt8

        public init(rawValue: UInt8) { self.rawValue = rawValue }

        public init(profiles: Bool, propertyExchange: Bool, processInquiry: Bool) {
            rawValue = (profiles ? Self.profilesBit : 0)
                | (propertyExchange ? Self.propertyExchangeBit : 0)
                | (processInquiry ? Self.processInquiryBit : 0)
        }

        public var profiles: Bool {
            get { rawValue & Self.profilesBit != 0 }
            set { set(Self.profilesBit, newValue) }
        }
        public var propertyExchange: Bool {
            get { rawValue & Self.propertyExchangeBit != 0 }
            set { set(Self.propertyExchangeBit, newValue) }
        }
        public var processInquiry: Bool {
            get { rawValue & Self.processInquiryBit != 0 }
            set { set(Self.processInquiryBit, newValue) }
        }

        private mutating func set(_ bit: UInt8, _ on: Bool) {
            if on { rawValue |= bit } else { rawValue &= ~bit }
        }
    }
    public var categories: Categories
    /// Receivable Maximum SysEx Message Size in bytes (28-bit, at least 128).
    public var maxSysEx: UInt32
    /// Initiator's Output Path Id (Version 2). `nil` for a Version 1 message.
    public var outputPathId: UInt8?
    /// Function Block of the Responder (Version 2, Reply to Discovery only).
    /// `0x7F` means no Function Block. Must be `nil` for Discovery (`0x70`).
    public var functionBlock: UInt8?

    public init(manufacturerId: [UInt8],
                deviceFamily: UInt16,
                deviceModel: UInt16,
                softwareRev: UInt32,
                categories: Categories,
                maxSysEx: UInt32,
                outputPathId: UInt8? = 0,
                functionBlock: UInt8? = nil) {
        self.manufacturerId = manufacturerId
        self.deviceFamily = deviceFamily
        self.deviceModel = deviceModel
        self.softwareRev = softwareRev
        self.categories = categories
        self.maxSysEx = maxSysEx
        self.outputPathId = outputPathId
        self.functionBlock = functionBlock
    }

    /// Validate semantic rules (manufacturer ID form, minimum SysEx size) and
    /// that every field fits its wire field.
    public func validate() throws {
        if manufacturerId.count == 1 {
            guard manufacturerId[0] != 0x00 else { throw MIDIError.malformedPacket("invalid 1-byte manufacturerId 0x00") }
        } else if manufacturerId.count == 3 {
            guard manufacturerId[0] == 0x00 else { throw MIDIError.malformedPacket("3-byte manufacturerId must start with 0x00") }
        } else {
            throw MIDIError.malformedPacket("manufacturerId must be 1 or 3 bytes")
        }
        guard maxSysEx >= 128 else {
            throw MIDIError.valueOutOfRange(name: "maxSysEx", value: UInt64(maxSysEx), range: 128...0x0FFF_FFFF)
        }
        try validateWireFields()
    }

    /// Checks only that each field fits its wire field (no semantic rules).
    func validateWireFields() throws {
        guard manufacturerId.count == 1 || manufacturerId.count == 3 else {
            throw MIDIError.malformedPacket("manufacturerId must be 1 or 3 bytes")
        }
        try MidiCiEncoding.require7Bit(manufacturerId, "manufacturerId")
        try MidiCiEncoding.require(UInt64(deviceFamily), fitsIn: 14, "deviceFamily")
        try MidiCiEncoding.require(UInt64(deviceModel), fitsIn: 14, "deviceModel")
        try MidiCiEncoding.require(UInt64(softwareRev), fitsIn: 28, "softwareRev")
        try MidiCiEncoding.require(UInt64(categories.rawValue), fitsIn: 7, "categories")
        try MidiCiEncoding.require(UInt64(maxSysEx), fitsIn: 28, "maxSysEx")
        if let outputPathId { try MidiCiEncoding.require(UInt64(outputPathId), fitsIn: 7, "outputPathId") }
        if let functionBlock {
            try MidiCiEncoding.require(UInt64(functionBlock), fitsIn: 7, "functionBlock")
            guard outputPathId != nil else {
                throw MIDIError.malformedPacket("functionBlock requires outputPathId")
            }
        }
    }

    /// Serialize to the wire bytes following the Destination MUID.
    public func sysEx7Bytes() -> [UInt8] {
        var bytes: [UInt8] = manufacturerId.count == 1 ? [manufacturerId[0], 0, 0] : manufacturerId
        bytes += MidiCiEncoding.encode14LE(deviceFamily)
        bytes += MidiCiEncoding.encode14LE(deviceModel)
        bytes += MidiCiEncoding.encode28LE(softwareRev)
        bytes.append(categories.rawValue & 0x7F)
        bytes += MidiCiEncoding.encode28LE(maxSysEx)
        if let outputPathId {
            bytes.append(outputPathId & 0x7F)
            if let functionBlock { bytes.append(functionBlock & 0x7F) }
        }
        return bytes
    }

    /// Same as ``sysEx7Bytes()``; MIDI-CI has one byte layout.
    public func sysEx8Bytes() -> [UInt8] { sysEx7Bytes() }

    /// Parse the wire bytes following the Destination MUID. Accepts exactly
    /// 16 (Version 1), 17 (Version 2 Discovery) or 18 (Version 2 Reply) bytes.
    public init?(sysEx7Bytes bytes: [UInt8]) {
        guard (Self.version1Length...Self.version1Length + 2).contains(bytes.count),
              bytes.allSatisfy({ $0 <= 0x7F }) else { return nil }
        let mfr = Array(bytes[0..<3])
        let manufacturerId = (mfr[0] != 0 && mfr[1] == 0 && mfr[2] == 0) ? [mfr[0]] : mfr
        self.init(manufacturerId: manufacturerId,
                  deviceFamily: MidiCiEncoding.decode14LE(bytes[3..<5]),
                  deviceModel: MidiCiEncoding.decode14LE(bytes[5..<7]),
                  softwareRev: MidiCiEncoding.decode28LE(bytes[7..<11]),
                  categories: Categories(rawValue: bytes[11]),
                  maxSysEx: MidiCiEncoding.decode28LE(bytes[12..<16]),
                  outputPathId: bytes[safe: 16],
                  functionBlock: bytes[safe: 17])
    }

    /// Same as ``init(sysEx7Bytes:)``; MIDI-CI has one byte layout.
    public init?(sysEx8Bytes bytes: [UInt8]) {
        self.init(sysEx7Bytes: bytes)
    }
}
