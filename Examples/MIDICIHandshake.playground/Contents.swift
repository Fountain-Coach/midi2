import MIDI2
import Foundation

// Build a MIDI-CI Discovery Inquiry (M2-101-UM v1.2, Table 6) and parse it back.
let discovery = try MidiCiEnvelope(
    subId2: 0x70,
    sourceMuid: 0x0123456,
    destinationMuid: MidiCiEnvelope.broadcastMuid,
    body: .discovery(MidiCiDiscoveryBody(
        manufacturerId: [0x7D],
        deviceFamily: 0x0001,
        deviceModel: 0x0002,
        softwareRev: 0,
        categories: .init(profiles: true, propertyExchange: true, processInquiry: false),
        maxSysEx: 512
    ))
)
let frame = [0xF0] + discovery.sysEx7Payload() + [0xF7]
print(frame.map { String(format: "%02X", $0) }.joined(separator: " "))

let parsed = try MidiCiEnvelope(sysEx7Payload: Array(frame.dropFirst().dropLast()))
if case let .discovery(body) = parsed.body {
    print("Discovery from MUID \(parsed.sourceMuid), max SysEx \(body.maxSysEx)")
}
