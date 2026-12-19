import XCTest
@testable import MIDI2

final class MidiCiDiscoveryBodyTests: XCTestCase {
    private func body(_ mfr: [UInt8], outputPathId: UInt8? = 0, functionBlock: UInt8? = nil) -> MidiCiDiscoveryBody {
        MidiCiDiscoveryBody(manufacturerId: mfr, deviceFamily: 0x2345, deviceModel: 0x1234, softwareRev: 0x010203,
                            categories: .init(profiles: true, propertyExchange: false, processInquiry: true),
                            maxSysEx: 0x0ABCDEF, outputPathId: outputPathId, functionBlock: functionBlock)
    }

    func testRoundTripVersion1Version2AndReply() {
        for b in [body([0x00, 0x01, 0x02], outputPathId: nil), body([0x7D]), body([0x7D], functionBlock: 3)] {
            XCTAssertEqual(MidiCiDiscoveryBody(sysEx7Bytes: b.sysEx7Bytes()), b)
            XCTAssertEqual(MidiCiDiscoveryBody(sysEx8Bytes: b.sysEx8Bytes()), b)
        }
    }

    func testLayoutFollowsTable6() {
        XCTAssertEqual(body([0x7D]).sysEx7Bytes(), [
            0x7D, 0x00, 0x00,             // manufacturer, 1-byte ID padded
            0x45, 0x46,                   // family 0x2345 LSB first
            0x34, 0x24,                   // model 0x1234 LSB first
            0x03, 0x04, 0x04, 0x00,       // software revision
            0x14,                         // categories: bit 2 profiles, bit 4 process inquiry
            0x6F, 0x1B, 0x2F, 0x05,       // max SysEx 0x0ABCDEF LSB first
            0x00                          // output path id
        ])
    }

    func testCategoryBits() {
        XCTAssertEqual(MidiCiDiscoveryBody.Categories(profiles: true, propertyExchange: false, processInquiry: false).rawValue, 0x04)
        XCTAssertEqual(MidiCiDiscoveryBody.Categories(profiles: false, propertyExchange: true, processInquiry: false).rawValue, 0x08)
        XCTAssertEqual(MidiCiDiscoveryBody.Categories(profiles: false, propertyExchange: false, processInquiry: true).rawValue, 0x10)
        var reserved = MidiCiDiscoveryBody.Categories(rawValue: 0x43)
        XCTAssertFalse(reserved.profiles)
        reserved.profiles = true
        XCTAssertEqual(reserved.rawValue, 0x47)
    }

    func testManufacturerIdForms() {
        XCTAssertEqual(MidiCiDiscoveryBody(sysEx7Bytes: body([0x00, 0x20, 0x33]).sysEx7Bytes())?.manufacturerId, [0x00, 0x20, 0x33])
        XCTAssertEqual(MidiCiDiscoveryBody(sysEx7Bytes: body([0x41]).sysEx7Bytes())?.manufacturerId, [0x41])
    }

    func testWrongLengthsFail() {
        XCTAssertNil(MidiCiDiscoveryBody(sysEx7Bytes: [0x00, 0x00, 0x00]))
        XCTAssertNil(MidiCiDiscoveryBody(sysEx7Bytes: [UInt8](repeating: 0, count: 15)))
        XCTAssertNil(MidiCiDiscoveryBody(sysEx7Bytes: [UInt8](repeating: 0, count: 19)))
    }
}
