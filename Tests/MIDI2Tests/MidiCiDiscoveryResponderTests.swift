import XCTest
@testable import MIDI2
@testable import MIDI2CI

final class MidiCiDiscoveryResponderTests: XCTestCase {
    let advertisement = MidiCiDiscoveryBody(
        manufacturerId: [0x00, 0x20, 0x33],
        deviceFamily: 0x1234,
        deviceModel: 0x1678,
        softwareRev: 0x00010001,
        categories: .init(profiles: true, propertyExchange: true, processInquiry: true),
        maxSysEx: 2048
    )

    func testDiscoveryRequestProducesReplyToDiscovery() throws {
        let responder = try MidiCiDiscoveryResponder(muid: 0x0A0B0C0, advertisement: advertisement)
        let request = try MidiCiEnvelope(
            subId2: 0x70, sourceMuid: 0x0123456, destinationMuid: MidiCiEnvelope.broadcastMuid,
            body: .discovery(MidiCiDiscoveryBody(
                manufacturerId: [0x7D], deviceFamily: 0, deviceModel: 0, softwareRev: 0,
                categories: .init(profiles: false, propertyExchange: false, processInquiry: false),
                maxSysEx: 512, outputPathId: 5)))

        let response = try XCTUnwrap(responder.respond(to: request))
        XCTAssertEqual(response.subId2, 0x71)
        XCTAssertEqual(response.deviceId, .functionBlock)
        XCTAssertEqual(response.sourceMuid, 0x0A0B0C0)
        XCTAssertEqual(response.destinationMuid, 0x0123456)
        guard case .discovery(let body) = response.body else {
            return XCTFail("expected MIDI-CI Reply to Discovery")
        }
        XCTAssertEqual(body.manufacturerId, advertisement.manufacturerId)
        XCTAssertEqual(body.categories, advertisement.categories)
        XCTAssertEqual(body.outputPathId, 5)
        XCTAssertEqual(body.functionBlock, 0x7F)
        XCTAssertEqual(try MidiCiEnvelope(sysEx8Payload: response.sysEx8Payload()), response)
    }

    func testResponderDoesNotClaimOtherCIOperations() throws {
        let responder = try MidiCiDiscoveryResponder(muid: 1, advertisement: advertisement)
        let profileInquiry = try MidiCiEnvelope(deviceId: .channel(Uint4(0)!), subId2: 0x20,
                                                sourceMuid: 2, destinationMuid: 1, body: .raw([]))
        XCTAssertNil(responder.respond(to: profileInquiry))
        let reply = try XCTUnwrap(responder.respond(to: try MidiCiEnvelope(
            subId2: 0x70, sourceMuid: 2, destinationMuid: MidiCiEnvelope.broadcastMuid, body: .discovery(advertisement))))
        XCTAssertNil(responder.respond(to: reply))
    }

    func testResponderRejectsInvalidMuid() {
        XCTAssertThrowsError(try MidiCiDiscoveryResponder(muid: 0, advertisement: advertisement))
        XCTAssertThrowsError(try MidiCiDiscoveryResponder(muid: MidiCiEnvelope.broadcastMuid, advertisement: advertisement))
    }
}
