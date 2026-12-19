import XCTest
@testable import MIDI2

final class MidiCiAckNakBodyTests: XCTestCase {
    func testRoundTrip() {
        let body = MidiCiAckNakBody(originalSubId2: 0x22, statusCode: 0x04, statusData: 0,
                                    details: [0x7E, 0x00, 0x01, 0x02, 0x03], message: "Profile not supported")
        XCTAssertEqual(MidiCiAckNakBody(sysEx7Bytes: body.sysEx7Bytes()), body)
        XCTAssertEqual(MidiCiAckNakBody(sysEx8Bytes: body.sysEx8Bytes()), body)
    }

    func testLayout() {
        let body = MidiCiAckNakBody(originalSubId2: 0x34, statusCode: 0x43, statusData: 0x05, message: "ok")
        XCTAssertEqual(body.sysEx7Bytes(), [0x34, 0x43, 0x05, 0, 0, 0, 0, 0, 0x02, 0x00, 0x6F, 0x6B])
    }

    func testLengthMismatchIsRejected() {
        XCTAssertNil(MidiCiAckNakBody(sysEx7Bytes: [0x34, 0x43, 0x05, 0, 0, 0, 0, 0, 0x03, 0x00, 0x6F, 0x6B]))
        XCTAssertNil(MidiCiAckNakBody(sysEx7Bytes: []))
    }
}
