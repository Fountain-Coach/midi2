import XCTest
@testable import MIDI2

final class MidiCiDiscoveryBodyValidationTests: XCTestCase {
    private func body(_ mfr: [UInt8], family: UInt16 = 0, maxSysEx: UInt32 = 512,
                      outputPathId: UInt8? = 0, functionBlock: UInt8? = nil) -> MidiCiDiscoveryBody {
        MidiCiDiscoveryBody(manufacturerId: mfr, deviceFamily: family, deviceModel: 0, softwareRev: 0,
                            categories: .init(profiles: false, propertyExchange: false, processInquiry: false),
                            maxSysEx: maxSysEx, outputPathId: outputPathId, functionBlock: functionBlock)
    }

    func testValidBodyPasses() {
        XCTAssertNoThrow(try body([0x7D]).validate())
        XCTAssertNoThrow(try body([0x00, 0x20, 0x33], functionBlock: 0x7F).validate())
    }

    func testInvalidManufacturerIdLengthsThrow() {
        XCTAssertThrowsError(try body([0x01, 0x02]).validate())
    }

    func testInvalidOneByteZeroThrows() {
        XCTAssertThrowsError(try body([0x00]).validate())
    }

    func testInvalidThreeByteFirstNotZeroThrows() {
        XCTAssertThrowsError(try body([0x01, 0x02, 0x03]).validate())
    }

    func testFieldRangesThrow() {
        XCTAssertThrowsError(try body([0x7D], family: 0x4000).validate())
        XCTAssertThrowsError(try body([0x7D], maxSysEx: 127).validate())
        XCTAssertThrowsError(try body([0x7D], maxSysEx: 0x1000_0000).validate())
        XCTAssertThrowsError(try body([0x7D], outputPathId: 0x80).validate())
        XCTAssertThrowsError(try body([0x7D], outputPathId: nil, functionBlock: 1).validate())
    }
}
