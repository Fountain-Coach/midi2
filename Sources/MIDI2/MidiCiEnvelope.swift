/// Universal System Exclusive Device ID of a MIDI-CI message.
///
/// M2-101-UM v1.2 §5.2.1, Table 5: `0x00–0x0F` address MIDI Channels 1–16,
/// `0x7E` the whole Group, `0x7F` the whole Function Block. `0x10–0x7D` are
/// reserved and rejected.
public enum MidiCiDeviceId: Equatable, Hashable, Sendable {
    case channel(Uint4)
    case group
    case functionBlock

    public var rawValue: UInt8 {
        switch self {
        case .channel(let ch): return ch.rawValue
        case .group: return 0x7E
        case .functionBlock: return 0x7F
        }
    }

    public init?(rawValue: UInt8) {
        switch rawValue {
        case 0x00...0x0F: self = .channel(Uint4(rawValue)!)
        case 0x7E: self = .group
        case 0x7F: self = .functionBlock
        default: return nil
        }
    }
}

/// A complete MIDI-CI Universal System Exclusive message, without the
/// `F0`/`F7` framing bytes.
///
/// M2-101-UM v1.2 §5.2.1, Table 5:
/// `7E <Device ID> 0D <Sub-ID#2> <Version> <Source MUID 4> <Destination MUID 4> <Data…>`.
/// MUIDs are 28-bit values sent as four 7-bit bytes, LSB first.
///
/// Parsing never loses bytes: when the data after the Destination MUID does
/// not exactly match a typed layout this package implements, the body is kept
/// as ``MidiCiBody/raw(_:)``, so `sysEx7Payload()` of a parsed envelope always
/// reproduces the input.
public struct MidiCiEnvelope: Equatable, Sendable {
    /// Universal Non-Real Time System Exclusive ID. MIDI-CI is never real-time.
    public static let universalNonRealtime: UInt8 = 0x7E
    /// Universal System Exclusive Sub-ID#1 for MIDI-CI.
    public static let subId1: UInt8 = 0x0D
    /// The Broadcast MUID (`7F 7F 7F 7F` on the wire).
    public static let broadcastMuid: UInt32 = 0x0FFF_FFFF
    /// MIDI-CI Message Version/Format defined by M2-101-UM v1.2.
    public static let version1_2: UInt8 = 0x02
    /// Length of the fixed header from `7E` through the Destination MUID.
    public static let headerLength = 13

    public var deviceId: MidiCiDeviceId
    public var subId2: UInt8
    public var version: UInt8
    public var sourceMuid: UInt32
    public var destinationMuid: UInt32
    public var body: MidiCiBody

    /// Creates a validated envelope.
    ///
    /// Throws when a MUID exceeds 28 bits, `subId2`/`version` exceed 7 bits,
    /// a typed body is paired with a Sub-ID#2 it does not belong to, or a body
    /// field does not fit its wire field.
    public init(deviceId: MidiCiDeviceId = .functionBlock,
                subId2: UInt8,
                version: UInt8 = MidiCiEnvelope.version1_2,
                sourceMuid: UInt32,
                destinationMuid: UInt32,
                body: MidiCiBody) throws {
        try MidiCiEncoding.require(UInt64(subId2), fitsIn: 7, "subId2")
        try MidiCiEncoding.require(UInt64(version), fitsIn: 7, "version")
        try MidiCiEncoding.require(UInt64(sourceMuid), fitsIn: 28, "sourceMuid")
        try MidiCiEncoding.require(UInt64(destinationMuid), fitsIn: 28, "destinationMuid")
        try body.validate(subId2: subId2)
        self.deviceId = deviceId
        self.subId2 = subId2
        self.version = version
        self.sourceMuid = sourceMuid
        self.destinationMuid = destinationMuid
        self.body = body
    }

    private init(unchecked deviceId: MidiCiDeviceId, subId2: UInt8, version: UInt8,
                 sourceMuid: UInt32, destinationMuid: UInt32, body: MidiCiBody) {
        self.deviceId = deviceId
        self.subId2 = subId2
        self.version = version
        self.sourceMuid = sourceMuid
        self.destinationMuid = destinationMuid
        self.body = body
    }

    /// Serialize to the SysEx7 payload (the bytes between `F0` and `F7`).
    public func sysEx7Payload() -> [UInt8] {
        var bytes: [UInt8] = [Self.universalNonRealtime, deviceId.rawValue, Self.subId1,
                              subId2 & 0x7F, version & 0x7F]
        bytes += MidiCiEncoding.encode28LE(sourceMuid)
        bytes += MidiCiEncoding.encode28LE(destinationMuid)
        bytes += body.wireBytes
        return bytes
    }

    /// Serialize for a UMP SysEx8 / MDS carrier. MIDI-CI defines one byte
    /// layout, so this is identical to ``sysEx7Payload()``.
    public func sysEx8Payload() -> [UInt8] {
        sysEx7Payload()
    }

    /// Parse the SysEx7 payload (the bytes between `F0` and `F7`).
    public init(sysEx7Payload bytes: [UInt8]) throws {
        guard bytes.count >= Self.headerLength else {
            throw MIDIError.malformedPacket("MIDI-CI payload shorter than \(Self.headerLength)-byte header")
        }
        guard bytes[0] == Self.universalNonRealtime else {
            throw MIDIError.malformedPacket("MIDI-CI requires Universal Non-Real Time 0x7E")
        }
        guard let deviceId = MidiCiDeviceId(rawValue: bytes[1]) else {
            throw MIDIError.malformedPacket("reserved MIDI-CI Device ID 0x\(String(bytes[1], radix: 16)) (allowed: 0x00-0x0F, 0x7E, 0x7F)")
        }
        guard bytes[2] == Self.subId1 else {
            throw MIDIError.malformedPacket("invalid MIDI-CI Sub-ID#1")
        }
        try MidiCiEncoding.require7Bit(bytes, "MIDI-CI byte")
        let subId2 = bytes[3]
        let data = Array(bytes[Self.headerLength...])
        self.init(unchecked: deviceId,
                  subId2: subId2,
                  version: bytes[4],
                  sourceMuid: MidiCiEncoding.decode28LE(bytes[5..<9]),
                  destinationMuid: MidiCiEncoding.decode28LE(bytes[9..<13]),
                  body: MidiCiBody(subId2: subId2, wireBytes: data))
    }

    /// Parse a payload received over UMP SysEx8 / MDS. Same layout as SysEx7.
    public init(sysEx8Payload bytes: [UInt8]) throws {
        try self.init(sysEx7Payload: bytes)
    }
}

/// The message-specific data of a MIDI-CI message (everything after the
/// Destination MUID).
public enum MidiCiBody: Equatable, Sendable {
    /// Discovery (`0x70`) and Reply to Discovery (`0x71`), Tables 6 and 8.
    case discovery(MidiCiDiscoveryBody)
    /// Invalidate MUID (`0x7E`), Table 12.
    case invalidateMuid(targetMuid: UInt32)
    /// MIDI-CI ACK (`0x7D`) and NAK (`0x7F`) in the Version 2 layout, Tables 13 and 15.
    case ackNak(MidiCiAckNakBody)
    /// Inquiry/Reply Property Exchange Capabilities (`0x30`/`0x31`), Tables 30 and 32.
    case propertyExchangeCapabilities(MidiCiPECapabilitiesBody)
    /// Property Exchange data messages: Get, Set, Subscription and their
    /// replies (`0x34`–`0x39`) and Notify (`0x3F`), Tables 33–39.
    case propertyData(MidiCiPropertyDataBody)
    /// Any other message, or a message whose data does not exactly match the
    /// typed layout (for example a Version 1 NAK, or a future version with
    /// appended fields). Kept verbatim.
    case raw([UInt8])

    public static let discoverySubIds: Set<UInt8> = [0x70, 0x71]
    public static let ackNakSubIds: Set<UInt8> = [0x7D, 0x7F]
    public static let peCapabilitiesSubIds: Set<UInt8> = [0x30, 0x31]
    public static let propertyDataSubIds: Set<UInt8> = [0x34, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3F]
    public static let invalidateMuidSubId: UInt8 = 0x7E

    /// Wire bytes following the Destination MUID.
    public var wireBytes: [UInt8] {
        switch self {
        case .discovery(let b): return b.sysEx7Bytes()
        case .invalidateMuid(let target): return MidiCiEncoding.encode28LE(target)
        case .ackNak(let b): return b.sysEx7Bytes()
        case .propertyExchangeCapabilities(let b): return b.sysEx7Bytes()
        case .propertyData(let b): return b.sysEx7Bytes()
        case .raw(let bytes): return bytes
        }
    }

    /// Decode the data for `subId2`, falling back to ``raw(_:)`` when the bytes
    /// do not exactly fit the typed layout.
    public init(subId2: UInt8, wireBytes bytes: [UInt8]) {
        switch subId2 {
        case _ where Self.discoverySubIds.contains(subId2):
            if let b = MidiCiDiscoveryBody(sysEx7Bytes: bytes),
               subId2 == 0x71 || b.functionBlock == nil {
                self = .discovery(b); return
            }
        case Self.invalidateMuidSubId where bytes.count == 4:
            self = .invalidateMuid(targetMuid: MidiCiEncoding.decode28LE(bytes[0..<4])); return
        case _ where Self.ackNakSubIds.contains(subId2):
            if let b = MidiCiAckNakBody(sysEx7Bytes: bytes) { self = .ackNak(b); return }
        case _ where Self.peCapabilitiesSubIds.contains(subId2):
            if let b = MidiCiPECapabilitiesBody(sysEx7Bytes: bytes) { self = .propertyExchangeCapabilities(b); return }
        case _ where Self.propertyDataSubIds.contains(subId2):
            if let b = MidiCiPropertyDataBody(sysEx7Bytes: bytes) { self = .propertyData(b); return }
        default:
            break
        }
        self = .raw(bytes)
    }

    func validate(subId2: UInt8) throws {
        func expect(_ ok: Bool, _ what: String) throws {
            guard ok else {
                throw MIDIError.malformedPacket("\(what) body cannot be sent with Sub-ID#2 0x\(String(subId2, radix: 16))")
            }
        }
        switch self {
        case .discovery(let b):
            try expect(Self.discoverySubIds.contains(subId2), "discovery")
            try expect(subId2 == 0x71 || b.functionBlock == nil, "discovery with functionBlock")
            try b.validateWireFields()
        case .invalidateMuid(let target):
            try expect(subId2 == Self.invalidateMuidSubId, "invalidateMuid")
            try MidiCiEncoding.require(UInt64(target), fitsIn: 28, "targetMuid")
        case .ackNak(let b):
            try expect(Self.ackNakSubIds.contains(subId2), "ackNak")
            try b.validate()
        case .propertyExchangeCapabilities(let b):
            try expect(Self.peCapabilitiesSubIds.contains(subId2), "propertyExchangeCapabilities")
            try b.validate()
        case .propertyData(let b):
            try expect(Self.propertyDataSubIds.contains(subId2), "propertyData")
            try b.validate()
        case .raw(let bytes):
            try MidiCiEncoding.require7Bit(bytes, "raw body byte")
        }
    }
}
