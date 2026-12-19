import XCTest
@testable import MIDI2

final class MidiCiEnvelopeTests: XCTestCase {
    func testRoundTripSysEx7() throws {
        let env = try MidiCiEnvelope(deviceId: .channel(Uint4(1)!), subId2: 0x22, sourceMuid: 0x0ABCDEF,
                                     destinationMuid: 0x0123456, body: .raw([0x7E, 0x00, 0x00, 0x01, 0x02]))
        let payload = env.sysEx7Payload()
        XCTAssertEqual(Array(payload.prefix(5)), [0x7E, 0x01, 0x0D, 0x22, 0x02])
        XCTAssertEqual(try MidiCiEnvelope(sysEx7Payload: payload), env)
    }

    func testSysEx8PayloadUsesTheSameLayout() throws {
        let env = try MidiCiEnvelope(deviceId: .group, subId2: 0x36, sourceMuid: 1, destinationMuid: 2,
                                     body: .propertyData(.init(requestId: 3, headerJSON: #"{"resource":"X"}"#,
                                                               propertyData: [1, 2, 3])))
        XCTAssertEqual(env.sysEx8Payload(), env.sysEx7Payload())
        XCTAssertEqual(try MidiCiEnvelope(sysEx8Payload: env.sysEx8Payload()), env)
    }

    func testMuidsAreSevenBitLsbFirst() throws {
        let env = try MidiCiEnvelope(subId2: 0x7E, sourceMuid: 0x0FFF_FFFE, destinationMuid: MidiCiEnvelope.broadcastMuid,
                                     body: .invalidateMuid(targetMuid: 0x80))
        XCTAssertEqual(env.sysEx7Payload(), [0x7E, 0x7F, 0x0D, 0x7E, 0x02,
                                             0x7E, 0x7F, 0x7F, 0x7F,
                                             0x7F, 0x7F, 0x7F, 0x7F,
                                             0x00, 0x01, 0x00, 0x00])
    }
}
