import MIDI2

/// Provides the standard MIDI-CI Reply to Discovery for a MIDI 2.0 instrument.
///
/// Transport adapters own packet I/O. This type owns the reusable protocol
/// boundary: when a Discovery (`0x70`) envelope arrives, it returns a Reply to
/// Discovery (`0x71`) from the responder's MUID to the initiator's MUID,
/// carrying the instrument's advertised identity and supported categories and
/// echoing the initiator's Output Path Id (M2-101-UM v1.2 §5.6).
public struct MidiCiDiscoveryResponder: Equatable, Sendable {
    /// The responder's own MUID (Source MUID of every reply).
    public let muid: UInt32
    /// The instrument advertisement returned for every Discovery request.
    public let advertisement: MidiCiDiscoveryBody

    /// - Parameters:
    ///   - muid: the responder's MUID; non-zero, below the Broadcast MUID.
    ///   - advertisement: identity data. Its `functionBlock` is sent in the
    ///     reply; `nil` is sent as `0x7F` (no Function Block).
    public init(muid: UInt32, advertisement: MidiCiDiscoveryBody) throws {
        try advertisement.validate()
        guard muid != 0, muid < MidiCiEnvelope.broadcastMuid else {
            throw MIDIError.malformedPacket("discovery responder MUID must be non-zero and below the Broadcast MUID")
        }
        self.muid = muid
        self.advertisement = advertisement
    }

    /// Respond to a parsed MIDI-CI envelope, or return `nil` for another CI
    /// operation that this responder does not own.
    public func respond(to request: MidiCiEnvelope) -> MidiCiEnvelope? {
        guard request.subId2 == 0x70, case .discovery(let inquiry) = request.body else { return nil }
        var reply = advertisement
        reply.outputPathId = inquiry.outputPathId ?? 0
        reply.functionBlock = advertisement.functionBlock ?? 0x7F
        return try? MidiCiEnvelope(
            deviceId: .functionBlock,
            subId2: 0x71,
            version: MidiCiEnvelope.version1_2,
            sourceMuid: muid,
            destinationMuid: request.sourceMuid,
            body: .discovery(reply)
        )
    }
}
