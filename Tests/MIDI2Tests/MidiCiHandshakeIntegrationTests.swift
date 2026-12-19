import XCTest
@testable import MIDI2

/// Discovery followed by a Property Exchange Get, entirely in spec frames.
final class MidiCiHandshakeIntegrationTests: XCTestCase {
    let initiator: UInt32 = 0x0123456
    let responder: UInt32 = 0x0654321

    func testDiscoveryFlow() throws {
        let inquiry = try MidiCiEnvelope(
            subId2: 0x70, sourceMuid: initiator, destinationMuid: MidiCiEnvelope.broadcastMuid,
            body: .discovery(MidiCiDiscoveryBody(
                manufacturerId: [0x7D], deviceFamily: 0, deviceModel: 0, softwareRev: 0,
                categories: .init(profiles: false, propertyExchange: true, processInquiry: false),
                maxSysEx: 512, outputPathId: 3)))
        let received = try MidiCiEnvelope(sysEx7Payload: inquiry.sysEx7Payload())
        guard case .discovery(let request) = received.body else { return XCTFail("expected discovery") }

        let reply = try MidiCiEnvelope(
            subId2: 0x71, sourceMuid: responder, destinationMuid: received.sourceMuid,
            body: .discovery(MidiCiDiscoveryBody(
                manufacturerId: [0x00, 0x20, 0x33], deviceFamily: 1, deviceModel: 1, softwareRev: 1,
                categories: .init(profiles: true, propertyExchange: true, processInquiry: true),
                maxSysEx: 2048, outputPathId: request.outputPathId, functionBlock: 0)))
        let parsed = try MidiCiEnvelope(sysEx7Payload: reply.sysEx7Payload())
        XCTAssertEqual(parsed.destinationMuid, initiator)
        guard case .discovery(let body) = parsed.body else { return XCTFail("expected discovery reply") }
        XCTAssertEqual(body.outputPathId, 3)
        XCTAssertEqual(body.functionBlock, 0)
    }

    func testPropertyExchangeGetFlow() throws {
        let get = try MidiCiEnvelope(subId2: 0x34, sourceMuid: initiator, destinationMuid: responder,
                                     body: .propertyData(.init(requestId: 7, headerJSON: #"{"resource":"ResourceList"}"#)))
        let received = try MidiCiEnvelope(sysEx8Payload: get.sysEx8Payload())
        guard case .propertyData(let request) = received.body else { return XCTFail("expected PE Get") }
        XCTAssertEqual(request.requestId, 7)

        let reply = try MidiCiEnvelope(subId2: 0x35, sourceMuid: responder, destinationMuid: received.sourceMuid,
                                       body: .propertyData(.init(requestId: request.requestId,
                                                                 headerJSON: #"{"status":200}"#,
                                                                 propertyData: Array("[]".utf8))))
        let parsed = try MidiCiEnvelope(sysEx8Payload: reply.sysEx8Payload())
        guard case .propertyData(let body) = parsed.body else { return XCTFail("expected PE Get reply") }
        XCTAssertEqual(body.requestId, 7)
        XCTAssertEqual(body.propertyData, Array("[]".utf8))
    }
}
