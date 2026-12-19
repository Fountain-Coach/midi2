import XCTest
@testable import MIDI2

/// Byte-exact MIDI-CI frames built field by field from the M2-101-UM v1.2
/// message tables (Tables 6, 8, 12, 13, 15, 30, 32, 33, 34; full SysEx
/// including F0/F7). They are independent of this package's encoder.
final class MidiCiWireConformanceTests: XCTestCase {
    static let initiatorMuid: UInt32 = 0x0049A56   // wire 56 34 12 00
    static let responderMuid: UInt32 = 0x08CD111   // wire 11 22 33 04

    static let frames: [(name: String, hex: String)] = [
        ("discoveryInquiry", "f07e7f0d7002563412007f7f7f7f7d000001000200010000000c0004000000f7"),
        ("discoveryReply", "f07e7f0d7102112233045634120000203301000200000100001c00100000007ff7"),
        ("invalidateMuid", "f07e7f0d7e02563412007f7f7f7f11223304f7"),
        ("nakV2", "f07e7f0d7f02112233045634120034410000000000000300626164f7"),
        ("ackTimeoutWait", "f07e7f0d7d02112233045634120034100a01020000000000f7"),
        ("peCapabilitiesInquiry", "f07e7f0d30025634120011223304010000f7"),
        ("peCapabilitiesReply", "f07e7f0d31021122330456341200040000f7"),
        ("peGetInquiry", "f07e7f0d340256341200112233040119007b227265736f75726365223a22446576696365496e666f227d010001000000f7"),
        ("peGetReply", "f07e7f0d35021122330456341200010e007b22737461747573223a3230307d010001001a007b226d616e756661637475726572223a224578616d706c65227df7"),
        ("nakV1", "f07e7f0d7f011122330456341200f7"),
        ("profileInquiryChannel3", "f07e020d20025634120011223304f7"),
    ]

    static func bytes(_ hex: String) -> [UInt8] {
        var out: [UInt8] = []
        var i = hex.startIndex
        while i < hex.endIndex {
            let j = hex.index(i, offsetBy: 2)
            out.append(UInt8(hex[i..<j], radix: 16)!)
            i = j
        }
        return out
    }

    static func payload(_ name: String) -> [UInt8] {
        let frame = bytes(frames.first { $0.name == name }!.hex)
        return Array(frame.dropFirst().dropLast())
    }

    static func frame(_ envelope: MidiCiEnvelope) -> [UInt8] {
        [0xF0] + envelope.sysEx7Payload() + [0xF7]
    }

    // MARK: - Round trip of every frame

    func testEveryFrameRoundTripsByteExactly() throws {
        for (name, hex) in Self.frames {
            let frame = Self.bytes(hex)
            let payload = Array(frame.dropFirst().dropLast())
            let env = try MidiCiEnvelope(sysEx7Payload: payload)
            XCTAssertEqual(env.sysEx7Payload(), payload, name)
            XCTAssertEqual(try MidiCiEnvelope(sysEx8Payload: payload), env, name)
        }
    }

    // MARK: - Typed decode and encode for each message

    func testDiscoveryInquiry() throws {
        let env = try MidiCiEnvelope(sysEx7Payload: Self.payload("discoveryInquiry"))
        XCTAssertEqual(env.deviceId, .functionBlock)
        XCTAssertEqual(env.subId2, 0x70)
        XCTAssertEqual(env.version, 0x02)
        XCTAssertEqual(env.sourceMuid, Self.initiatorMuid)
        XCTAssertEqual(env.destinationMuid, MidiCiEnvelope.broadcastMuid)
        guard case .discovery(let body) = env.body else { return XCTFail("expected discovery") }
        XCTAssertEqual(body.manufacturerId, [0x7D])
        XCTAssertEqual(body.deviceFamily, 1)
        XCTAssertEqual(body.deviceModel, 2)
        XCTAssertEqual(body.softwareRev, 1)
        XCTAssertTrue(body.categories.profiles)
        XCTAssertTrue(body.categories.propertyExchange)
        XCTAssertFalse(body.categories.processInquiry)
        XCTAssertEqual(body.maxSysEx, 512)
        XCTAssertEqual(body.outputPathId, 0)
        XCTAssertNil(body.functionBlock)

        let built = try MidiCiEnvelope(
            subId2: 0x70, sourceMuid: Self.initiatorMuid, destinationMuid: MidiCiEnvelope.broadcastMuid,
            body: .discovery(MidiCiDiscoveryBody(
                manufacturerId: [0x7D], deviceFamily: 1, deviceModel: 2, softwareRev: 1,
                categories: .init(profiles: true, propertyExchange: true, processInquiry: false),
                maxSysEx: 512)))
        XCTAssertEqual(Self.frame(built), Self.bytes(Self.frames[0].hex))
    }

    func testDiscoveryReply() throws {
        let env = try MidiCiEnvelope(sysEx7Payload: Self.payload("discoveryReply"))
        XCTAssertEqual(env.subId2, 0x71)
        XCTAssertEqual(env.sourceMuid, Self.responderMuid)
        XCTAssertEqual(env.destinationMuid, Self.initiatorMuid)
        guard case .discovery(let body) = env.body else { return XCTFail("expected discovery reply") }
        XCTAssertEqual(body.manufacturerId, [0x00, 0x20, 0x33])
        XCTAssertEqual(body.softwareRev, 1 << 7)
        XCTAssertEqual(body.categories.rawValue, 0x1C)
        XCTAssertEqual(body.maxSysEx, 2048)
        XCTAssertEqual(body.outputPathId, 0)
        XCTAssertEqual(body.functionBlock, 0x7F)

        let built = try MidiCiEnvelope(
            subId2: 0x71, sourceMuid: Self.responderMuid, destinationMuid: Self.initiatorMuid,
            body: .discovery(MidiCiDiscoveryBody(
                manufacturerId: [0x00, 0x20, 0x33], deviceFamily: 1, deviceModel: 2, softwareRev: 1 << 7,
                categories: .init(profiles: true, propertyExchange: true, processInquiry: true),
                maxSysEx: 2048, outputPathId: 0, functionBlock: 0x7F)))
        XCTAssertEqual(built.sysEx7Payload(), Self.payload("discoveryReply"))
    }

    func testInvalidateMuid() throws {
        let env = try MidiCiEnvelope(sysEx7Payload: Self.payload("invalidateMuid"))
        XCTAssertEqual(env.body, .invalidateMuid(targetMuid: Self.responderMuid))
        let built = try MidiCiEnvelope(subId2: 0x7E, sourceMuid: Self.initiatorMuid,
                                       destinationMuid: MidiCiEnvelope.broadcastMuid,
                                       body: .invalidateMuid(targetMuid: Self.responderMuid))
        XCTAssertEqual(built.sysEx7Payload(), Self.payload("invalidateMuid"))
    }

    func testNakVersion2() throws {
        let env = try MidiCiEnvelope(sysEx7Payload: Self.payload("nakV2"))
        XCTAssertEqual(env.subId2, 0x7F)
        guard case .ackNak(let body) = env.body else { return XCTFail("expected NAK") }
        XCTAssertEqual(body.originalSubId2, 0x34)
        XCTAssertEqual(body.statusCode, 0x41)
        XCTAssertEqual(body.statusData, 0)
        XCTAssertEqual(body.details, [0, 0, 0, 0, 0])
        XCTAssertEqual(body.message, "bad")
        let built = try MidiCiEnvelope(subId2: 0x7F, sourceMuid: Self.responderMuid,
                                       destinationMuid: Self.initiatorMuid,
                                       body: .ackNak(MidiCiAckNakBody(originalSubId2: 0x34, statusCode: 0x41, message: "bad")))
        XCTAssertEqual(built.sysEx7Payload(), Self.payload("nakV2"))
    }

    func testAckTimeoutWait() throws {
        let env = try MidiCiEnvelope(sysEx7Payload: Self.payload("ackTimeoutWait"))
        guard case .ackNak(let body) = env.body else { return XCTFail("expected ACK") }
        XCTAssertEqual(env.subId2, 0x7D)
        XCTAssertEqual(body.statusCode, 0x10)
        XCTAssertEqual(body.statusData, 0x0A)
        XCTAssertEqual(body.details, [0x01, 0x02, 0x00, 0x00, 0x00])
        XCTAssertEqual(body.message, "")
    }

    func testNakVersion1IsKeptRaw() throws {
        let env = try MidiCiEnvelope(sysEx7Payload: Self.payload("nakV1"))
        XCTAssertEqual(env.version, 1)
        XCTAssertEqual(env.body, .raw([]))
    }

    func testPropertyExchangeCapabilities() throws {
        let inquiry = try MidiCiEnvelope(sysEx7Payload: Self.payload("peCapabilitiesInquiry"))
        XCTAssertEqual(inquiry.body, .propertyExchangeCapabilities(.init(simultaneousRequests: 1)))
        let reply = try MidiCiEnvelope(sysEx7Payload: Self.payload("peCapabilitiesReply"))
        XCTAssertEqual(reply.body, .propertyExchangeCapabilities(.init(simultaneousRequests: 4, majorVersion: 0, minorVersion: 0)))
        let built = try MidiCiEnvelope(subId2: 0x30, sourceMuid: Self.initiatorMuid, destinationMuid: Self.responderMuid,
                                       body: .propertyExchangeCapabilities(.init(simultaneousRequests: 1)))
        XCTAssertEqual(built.sysEx7Payload(), Self.payload("peCapabilitiesInquiry"))
    }

    func testPropertyExchangeGet() throws {
        let inquiry = try MidiCiEnvelope(sysEx7Payload: Self.payload("peGetInquiry"))
        guard case .propertyData(let get) = inquiry.body else { return XCTFail("expected PE Get") }
        XCTAssertEqual(get.requestId, 1)
        XCTAssertEqual(String(decoding: get.header, as: UTF8.self), #"{"resource":"DeviceInfo"}"#)
        XCTAssertEqual(get.numberOfChunks, 1)
        XCTAssertEqual(get.chunkNumber, 1)
        XCTAssertEqual(get.propertyData, [])
        let built = try MidiCiEnvelope(subId2: 0x34, sourceMuid: Self.initiatorMuid, destinationMuid: Self.responderMuid,
                                       body: .propertyData(.init(requestId: 1, headerJSON: #"{"resource":"DeviceInfo"}"#)))
        XCTAssertEqual(built.sysEx7Payload(), Self.payload("peGetInquiry"))

        let reply = try MidiCiEnvelope(sysEx7Payload: Self.payload("peGetReply"))
        guard case .propertyData(let data) = reply.body else { return XCTFail("expected PE Get reply") }
        XCTAssertEqual(String(decoding: data.header, as: UTF8.self), #"{"status":200}"#)
        XCTAssertEqual(String(decoding: data.propertyData, as: UTF8.self), #"{"manufacturer":"Example"}"#)
    }

    func testChannelAddressedProfileInquiryKeptRaw() throws {
        let env = try MidiCiEnvelope(sysEx7Payload: Self.payload("profileInquiryChannel3"))
        XCTAssertEqual(env.deviceId, .channel(Uint4(2)!))
        XCTAssertEqual(env.subId2, 0x20)
        XCTAssertEqual(env.body, .raw([]))
    }

    // MARK: - Negative cases

    func testReservedDeviceIdIsRejected() {
        var payload = Self.payload("discoveryInquiry")
        for reserved: UInt8 in [0x10, 0x40, 0x7D] {
            payload[1] = reserved
            XCTAssertThrowsError(try MidiCiEnvelope(sysEx7Payload: payload), "0x\(String(reserved, radix: 16))")
        }
        XCTAssertNil(MidiCiDeviceId(rawValue: 0x10))
        XCTAssertEqual(MidiCiDeviceId(rawValue: 0x0F), .channel(Uint4(15)!))
        XCTAssertEqual(MidiCiDeviceId(rawValue: 0x7E), .group)
    }

    func testPayloadWithoutDeviceIdIsRejected() {
        // The pre-1.0 midi2 layout: 7E 0D <Sub-ID#2> <Version> ...
        var legacy: [UInt8] = [0x7E, 0x0D, 0x70, 0x01]
        legacy += [UInt8](repeating: 0, count: 20)
        XCTAssertThrowsError(try MidiCiEnvelope(sysEx7Payload: legacy))
    }

    func testRealtimeShortAndEightBitPayloadsAreRejected() {
        var payload = Self.payload("invalidateMuid")
        XCTAssertThrowsError(try MidiCiEnvelope(sysEx7Payload: Array(payload.prefix(12))))
        payload[0] = 0x7F
        XCTAssertThrowsError(try MidiCiEnvelope(sysEx7Payload: payload))
        payload = Self.payload("invalidateMuid")
        payload[payload.count - 1] = 0x80
        XCTAssertThrowsError(try MidiCiEnvelope(sysEx7Payload: payload))
    }

    func testNonMatchingLayoutFallsBackToRaw() throws {
        // Discovery with an appended future field keeps every byte.
        var payload = Self.payload("discoveryReply")
        payload.append(0x05)
        let env = try MidiCiEnvelope(sysEx7Payload: payload)
        guard case .raw(let data) = env.body else { return XCTFail("expected raw") }
        XCTAssertEqual(data.count, 19)
        XCTAssertEqual(env.sysEx7Payload(), payload)
        // A Function Block byte is only valid in a Reply to Discovery.
        var inquiry = Self.payload("discoveryInquiry")
        inquiry.append(0x00)
        guard case .raw = try MidiCiEnvelope(sysEx7Payload: inquiry).body else { return XCTFail("expected raw") }
    }

    func testEnvelopeInitValidatesFieldsAndBodySubId() {
        let inv = MidiCiBody.invalidateMuid(targetMuid: 1)
        XCTAssertThrowsError(try MidiCiEnvelope(subId2: 0x7E, sourceMuid: 0x1000_0000, destinationMuid: 1, body: inv))
        XCTAssertThrowsError(try MidiCiEnvelope(subId2: 0x7E, sourceMuid: 1, destinationMuid: 0x1000_0000, body: inv))
        XCTAssertThrowsError(try MidiCiEnvelope(subId2: 0x70, sourceMuid: 1, destinationMuid: 2, body: inv))
        XCTAssertThrowsError(try MidiCiEnvelope(subId2: 0x80, sourceMuid: 1, destinationMuid: 2, body: .raw([])))
        XCTAssertThrowsError(try MidiCiEnvelope(subId2: 0x20, sourceMuid: 1, destinationMuid: 2, body: .raw([0x80])))
        XCTAssertThrowsError(try MidiCiEnvelope(subId2: 0x7F, sourceMuid: 1, destinationMuid: 2,
                                                body: .ackNak(.init(originalSubId2: 0x34, statusCode: 0, details: [0]))))
        XCTAssertThrowsError(try MidiCiEnvelope(subId2: 0x34, sourceMuid: 1, destinationMuid: 2,
                                                body: .propertyData(.init(requestId: 0x80, header: []))))
        XCTAssertThrowsError(try MidiCiEnvelope(subId2: 0x30, sourceMuid: 1, destinationMuid: 2,
                                                body: .propertyExchangeCapabilities(.init(simultaneousRequests: 1, majorVersion: 0, minorVersion: nil))))
    }

    func testAckNakMessageTextEscapesNonAscii() {
        let body = MidiCiAckNakBody(originalSubId2: 0x34, statusCode: 0, message: "Beat \u{266A}")
        XCTAssertEqual(String(decoding: body.messageBytes, as: UTF8.self), #"Beat \u266a"#)
        XCTAssertEqual(MidiCiAckNakBody(sysEx7Bytes: body.sysEx7Bytes())?.message, #"Beat \u266a"#)
    }
}
