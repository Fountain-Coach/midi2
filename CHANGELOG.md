# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]
### Breaking — MIDI-CI wire framing (release only in the next MAJOR version, v1.0.0)
This is a breaking change under the SemVer policy in `AGENTS.md`. It must not
ship in a 0.13.x patch or 0.x minor release. The replaced API had no
deprecation window because its wire format never interoperated: every real
MIDI-CI message was rejected.
- Fixed: `MidiCiEnvelope` now follows M2-101-UM v1.2 §5.2.1 Table 5:
  `7E <Device ID> 0D <Sub-ID#2> <Version> <Source MUID> <Destination MUID> <Data>`.
  Before, it omitted the Device ID and both MUIDs. The Device ID is validated:
  `0x00–0x0F` are channels, `0x7E` the Group, `0x7F` the Function Block, and
  reserved values throw. MUIDs and all multi-byte fields are 7-bit, LSB first.
- Fixed: `MidiCiDiscoveryBody` now follows Tables 6–8. Manufacturer is always
  3 wire bytes, followed by family, model, software revision, category bitmap
  (bit 2 Profiles, bit 3 Property Exchange, bit 4 Process Inquiry; was bits
  0–2), max SysEx, then the v2 Output Path Id and the Reply's Function Block.
- Fixed: `MidiCiAckNakBody` now follows Tables 13–16: original Sub-ID#2,
  status code, status data, 5 detail bytes and the 14-bit message length.
  ACK and NAK are told apart by Sub-ID#2 (`0x7D`/`0x7F`).
- Fixed: `MidiCiDiscoveryResponder` answers with Reply to Discovery (`0x71`,
  was `0x70`), addressed to the initiator's MUID, and echoes the Output Path Id.
- Added: `MidiCiDeviceId`, `MidiCiPECapabilitiesBody` (`0x30`/`0x31`),
  `MidiCiPropertyDataBody` (`0x34`–`0x39`, `0x3F`), `MidiCiBody.invalidateMuid`
  and `MidiCiBody.raw`. Messages without a typed layout, and messages whose data
  does not exactly match one, are kept verbatim, so every parsed frame
  re-serializes byte-for-byte.
- Removed: `MidiCiEnvelope.Scope` and `scope` (MIDI-CI is always `0x7E`);
  `MidiCiBody.profiles`, `.propertyExchange` and `.processInquiry`. They were
  bound to Sub-ID#2 values that the spec assigns to other messages
  (`0x72` Endpoint, `0x7E` Invalidate MUID, `0x7C` reserved). The
  `MidiCiProfilesBody`, `MidiCiPropertyExchangeBody` and
  `MidiCiProcessInquiryBody` types remain for the MIDI2CI session models, but
  they are not MIDI-CI wire bodies.
- Migration:
  - `MidiCiEnvelope(scope:subId2:version:body:)` becomes
    `try MidiCiEnvelope(deviceId:subId2:version:sourceMuid:destinationMuid:body:)`.
  - `MidiCiDiscoveryBody.muid` moves to `MidiCiEnvelope.sourceMuid`.
  - `MidiCiDiscoveryResponder(advertisement:)` becomes
    `MidiCiDiscoveryResponder(muid:advertisement:)`.
  - `init(sysEx7Payload:)`, `init(sysEx8Payload:)`, `sysEx7Payload()` and
    `sysEx8Payload()` keep their names. SysEx8 uses the same byte layout.
  - Device family and model are 14-bit; values above `0x3FFF` now fail validation.

- Added a reusable `MidiCiDiscoveryResponder` and wired `midi2device` to answer
  MIDI-CI Discovery with its typed instrument advertisement.
- Extended `MIDI2Transports.RTPMidiSession` with typed Bonjour peer discovery,
  pre-bound UDP descriptor adoption, and contiguous 128-bit UMP packet-sequence
  datagrams for governed software peers while preserving explicit peer selection.

## [0.13.0] - 2026-11-09 (signed Git tag and GitHub source Release published)
### Changed
- Updated the declared six-document MIDI 2.0 corpus to the current MIDI-CI M2-101-UM v1.2.1 source (published 2025-12-18), retaining its SHA-256 and the prior v1.2 audit provenance.
- Regenerated structural/schema/OpenAPI and inverse normative-source evidence for the new corpus, with ephemeral checksum-verified source retrieval instead of adding the copyrighted PDF to Git.
### Added
- Source-backed MIDI-CI Property Exchange ACK 0x11 and NAK 0x12 flow-control status/detail fields in Swift and TypeScript, with negative and source-version tests. A versioned, JSON-projected candidate scenario protects source, wire vectors, witness paths and release boundaries. This is a bounded typed implementation, not proof of complete end-to-end MIDI-CI interoperability.
### Limitations
- Legacy Notify receive compatibility remains a separate runtime obligation; full PE transaction recovery, external devices, M2-124 network transport (PR #203), certification are not established by this source edition. Registries are optional, not a release DoD.

## [0.12.8] - 2026-09-21
### Fixed
- Accept multi-packet SysEx8 UMP payloads in the Linux RTP receiver.
- Retain the UDP sender for replies, preserve 32/64-bit packets, and carry
  complete multi-packet CI envelopes on both platforms.
- Reassemble SysEx8 only after its end fragment and route all Discovery
  fragments through midi2umpd's existing responder with a complete reply envelope.

## [0.12.7] - 2026-09-21
### Fixed
- Keep the ALSA polling loop off the main actor so RTP MIDI-CI replies can run.

## [0.12.6] - 2026-09-21
### Fixed
- Receive RTP-MIDI2 datagrams through the Linux socket's mutable byte buffer.

## [0.12.5] - 2026-09-21
### Fixed
- Fail closed when the RTP-MIDI2 listener cannot bind its requested UDP port.

## [0.12.4] - 2026-09-21
### Fixed
- Marked the RTP responder send helpers `@MainActor` for Swift 6 Linux builds.

## [0.12.3] - 2026-09-21
### Fixed
- Cast Linux `SOCK_DGRAM` to the `Int32` type required by `addrinfo`.

## [0.12.2] - 2026-09-21
### Fixed
- Corrected the Linux `addrinfo` initializer ordering so the RTP-MIDI2
  transport builds with the target's Swift toolchain.

## [0.12.0] - 2026-09-21
### Added
- Swift `MIDI2Transports` package with cross-platform RTP-MIDI2 UMP transport.
- UDP loopback coverage proving complete UMP messages cross two transport sessions.

## [0.12.1] - 2026-09-21
### Added
- Linux `midi2umpd` now routes its existing MIDI-CI responder over the public RTP-MIDI2 transport.
- RTP-MIDI2 transport accepts complete 32-, 64-, and 128-bit UMP messages.

## [0.11.0] - 2026-08-22
### Added
- Swift and TypeScript runtime state machines for compatibility selection, MIDI-CI transaction failure, profile channel allocation, Property Exchange resource errors, and software UMP ordering/reserved-value validation.
- Cross-language negative-path tests and runtime evidence for the remaining modeled frontiers; physical hardware interoperability remains explicitly excluded.

## [0.10.0] - 2026-08-22
### Added
- Swift and TypeScript `SMF2CLIP` writers with DCTPQ/DCS timing, clip boundaries, stable UMP ordering, and maximum-delta chunking.
- Cross-language MIDI Clip lifecycle tests and explicit runtime evidence for the bounded core claim.
- Runtime coverage entry for the implemented MIDI Clip behavior slice; related modeled behavior remains explicitly bounded until its state transitions have direct runtime evidence.

## [0.9.2] - 2026-08-16
### Added
- Documentation: README now links the evidence-backed runtime boundary, conformance checklist, and negative-test matrix.
- Runtime governance: machine-checked core software completeness boundary with explicit hardware-interoperability exclusion.
### Changed
- TypeScript: Profile session behavior now matches the Swift runtime for group preservation and enabled-state inquiry replies.
- Maintenance: consolidated compatible dependency and GitHub Action updates.

## [0.9.1] - 2025-12-21
### Added
- Swift: MIDI Clip File writer (`SMF2CLIP`) with DCTPQ/DCS timing support.
### Changed
- Swift/JS: Utility messages now use 4-bit opcodes with 20-bit payloads; added DCTPQ/DCS support and updated JR wrap handling.

## [0.9.0] - 2025-12-16
### Changed
- Docs: Comprehensive documentation audit - updated test counts (~199 TS tests), version references (0.9.0), gap-closure status (10/21 complete), and archived legacy docs with proper cross-references.
- Docs: Updated SECURITY.md supported versions to reflect v0.9.x as current stable.
- Docs: Updated PLAN.md to reflect completed v0.9.0 work and remaining gaps.
- Docs: Updated spec-compliance-dashboard.md with refreshed coverage metrics.

## [0.8.0] - 2025-12-15
### Added
- Docs: Marked Property Exchange subscription runtime implemented; spec audit/traceability updated.
- CI: Added CodeQL workflow (manual/scheduled and main pushes), removed duplicate midi2.js workflow; JavaScript CI fixed coverage dependency.
- Governance: CODEOWNERS set to @Contexter; security contact updated; issue/PR templates in place.
### Changed
- Compliance workflows continue-on-error; CodeQL skipped on PRs (non-blocking) for now.
- README documents required midi2demo CLI examples to satisfy DoD checks.

## [0.7.0] - 2025-11-28
### Added
- JS/TS: Introduced `midi2.js`, a CoreMIDI-free TypeScript/JavaScript library for MIDI 2.0 UMP, SysEx7/8 fragmentation/reassembly, MIDI‑CI envelopes, jitter-aware scheduler, and adapters (WebAudio/Three.js/Cannon.js). Bundled ESM+CJS+types via tsup; npm-ready package with `files: ["dist"]`.
- Validation: Stream opcode coverage extended to process inquiry; system status typing tightened; Node typings added for test fixtures.
### Changed
- Tooling: Upgraded vitest to 3.2.4 (resolving esbuild/vite advisories); added Node types to tsconfig and tests to satisfy type-checking; regenerated OpenAPI-derived guards.
- Docs: Root README now reflects both Swift and `midi2.js`; gap-plan/agents updated to current JS feature set and packaging status.

## [0.6.1] - 2025-11-04
### Added
- CI: Harden MIDI Association Workbench compliance runner
  - Explicit Electron install and native module rebuild via @electron/rebuild
  - Playwright system deps install on Linux; improved caching/retries
  - Headless controller resolves Electron from Workbench tree
### Changed
- Tests: Align JR receiver wrap semantics and Property Exchange error codes; update System Real-Time error expectation

## [0.4.0] - 2025-11-04
### Added
- Stream §5: Typed Endpoint Discovery, Stream Configuration (request/notification), Function Block info; FB discovery (filterBitmap) two-packet encoding; Group Terminal Blocks aggregate; CLI commands and tests.
- Strict reserved-bit validation and negative tests for Stream §5.
- Property Exchange: chunked GET/SET/NOTIFY with transaction reassembly; error codes/messages; zlib compression helpers; CLI demo; tests.
- Profiles: enable/disable/inquiry/details (version + channel mask); Profile Specific Data (PSD) SysEx7/8; CLI demos; tests.
- CI Device Discovery encode/decode and validation; manufacturer ID validation and tests.
- JR receiver for clock/timestamp reconstruction with wrap handling; tests.
- VRT-Protocol baselines for Stream, Profiles, and Property Exchange flows.
- DoD checklist + traceability; CI workflow with warnings-as-errors, tests, coverage gate (≥80%), and VRT-Protocol/doc verification.
### Changed
- README and man page updated with new CLI subcommands and examples.

## [0.3.0] - 2025-08-15
### Added
- Completed `TeatroAppleBridge` Core MIDI adapter with sender, receiver, and sequencer APIs plus grid/clock utilities.
- Added command-line demos and unit tests for the Apple bridge components.

## [0.2.0] - 2025-08-14
### Added
- Full implementation of the MIDI 2.0 specification.
- Auto-generated API documentation.
- Installation and upgrade instructions.

### Breaking
- None.

## [0.1.0] - 2024-04-01
### Added
- Initial release with core UMP structures and `midi2demo` CLI scaffold.
