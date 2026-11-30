# CamryDiag — Code Audit (initial static review)

Date: 2026-11-23
Scope: source currently committed on `main`:
- `CamryDiag/CamryDiagApp.swift`
- `CamryDiag/ContentView.swift`
- `CamryDiag/ELM327Client.swift`
- `CamryDiag/OBDModels.swift`
- `README.md`, `PROJECT_CONTEXT.md`

Review type: static source inspection only. No Xcode project, compiler run, iPhone, ELM327 adapter or vehicle session was available during this review. Findings are not a claim that the app has been built or hardware-tested.

## Executive summary

The repository contains a very small SwiftUI prototype, not yet a complete Xcode application or a robust OBD-II client. The UI and basic command flow are a useful starting point, but the transport layer can hang indefinitely, connection state is not safely isolated, and the RPM parser has an out-of-bounds condition.

Recommendation: do not connect this prototype to the vehicle as a dependable diagnostic tool yet. Fix the transport lifecycle and parser, add deterministic parser/transport tests, then build and test on a real iPhone with the actual adapter.

## Findings

### P0 — Fix before relying on live data

#### A1. RPM parser length guard is one byte short
File: `CamryDiag/OBDModels.swift`, `parseRPM(_:)`

The guard checks `b.count > i + 2`, but the calculation reads `b[i + 3]`. A truncated response containing only the service byte, PID and one data byte can pass the guard and then index outside the array.

Required fix:
- Require `i + 3 < b.count` (or equivalently `b.count >= i + 4`).
- Add tests for valid response `41 0C 1A F8`, truncated `41 0C 1A`, wrong PID and unrelated/negative responses.

#### A2. No command timeout or cancellation path
File: `CamryDiag/ELM327Client.swift`, `send(_:)` and receive handling

A command continuation is resumed only after a prompt is received or a transport error/completion occurs. If the adapter stays connected but never sends `>`, `send` can remain suspended indefinitely. The receive buffer can also grow without bound while waiting for a prompt.

Required fix:
- Add a bounded per-command timeout.
- Bound maximum buffered response size.
- Ensure timeout, task cancellation, disconnect and receive error all resolve the pending continuation exactly once.
- Ignore late data from a timed-out command safely; preferably use a single serialized command actor/state machine.

#### A3. Connection lifecycle and mutable state are not actor-isolated
File: `CamryDiag/ELM327Client.swift`

`connection`, `connectContinuation`, `receiveBuffer`, `pending`, `isConnected` and `status` are accessed from different execution contexts. Some state is touched on the Network queue, some on the caller's executor, and published properties are updated through ad hoc `DispatchQueue.main.async`. `disconnect()` also mutates state outside the queue used by the receive callbacks.

This creates race conditions and makes Swift 6 concurrency checking difficult. In particular, a cancelled/abandoned connection attempt can leave `connect()` suspended because the `.cancelled` state does not resume `connectContinuation`.

Required fix:
- Give the transport/session a single owner: preferably an actor, or a strictly queue-confined state machine.
- Make UI-observed state `@MainActor` isolated.
- Resolve connect continuation on ready, failed, cancelled and explicit timeout.
- Make disconnect idempotent and guarantee all pending operations are completed exactly once.
- Add tests for disconnect-during-connect, disconnect-during-command, reconnect and late callbacks.

### P1 — Correctness and robustness

#### A4. Parser silently drops non-hex tokens
File: `CamryDiag/OBDModels.swift`, `bytes(from:)`

Using `compactMap` silently removes tokens that are not hexadecimal. Adapter messages such as `UNABLE TO CONNECT`, `CAN ERROR`, `STOPPED` or malformed data can become a partial byte array. Parsing should first classify adapter status/error text, then validate a complete response frame; it should not salvage arbitrary hex-looking fragments from an error.

Required fix:
- Normalize ELM line endings/echo/headers in a dedicated framing layer.
- Return a typed result: valid payload, no data, adapter error, malformed response or timeout.
- Validate service and PID bytes and expected payload length before decoding.

#### A5. DTC parser does not validate complete payload structure
File: `CamryDiag/OBDModels.swift`, `parseDTCs(_:)`

The parser searches for the first `0x43` and decodes subsequent byte pairs. It does not validate the response structure, reject an odd trailing byte, distinguish negative responses, or explicitly handle multiple ECU frames. This is acceptable only as a narrow prototype parser, not as a reliable DTC decoder.

Required fix:
- Parse frames first, then decode DTC pairs from validated Mode 03 payloads.
- Handle zero padding and malformed/short payloads explicitly.
- Keep raw response and ECU header/source when available.
- Add fixtures for zero codes, one/multiple codes, malformed odd-length data, negative response and multiple ECU replies.

#### A6. Command concurrency is rejected rather than serialized
File: `CamryDiag/ELM327Client.swift`, `send(_:)`

The comment says commands are sequential, but a second concurrent caller receives `commandInProgress`; it is not queued. UI currently disables most overlapping actions, but future polling and background requests will need a real command queue.

Required fix:
- Implement one FIFO command executor, or expose an actor method that serializes requests.
- Define cancellation and priority behavior for disconnect/emergency stop.
- Keep exactly one in-flight request per adapter unless adapter capability is verified.

#### A7. ASCII conversion uses force unwrap
File: `CamryDiag/ELM327Client.swift`, `send(_:)`

`data(using: .ascii)!` can trap if a command contains non-ASCII characters. The UI does not currently accept arbitrary commands, but this API is not safe as a general client boundary.

Required fix:
- Validate/normalize command characters and return a typed invalid-command error; remove force unwrap.
- Restrict commands to allowed ASCII hex/AT syntax and append CR centrally.

#### A8. Connection can remain in an indeterminate state
File: `CamryDiag/ELM327Client.swift`, `connect(_:)`

The state handler handles `.ready` and `.failed`, but not `.waiting` or an explicit connection deadline. The connection attempt has no timeout. Network path or adapter issues can therefore leave the UI waiting without a useful explanation.

Required fix:
- Surface `.waiting` reasons and add a connect timeout.
- Ensure connection failure clears/cancels the connection and receive loop.
- Distinguish TCP-connected from ELM-initialized/OBD-ready states.

### P2 — MVP gaps versus PROJECT_CONTEXT.md

#### A9. Supported PID discovery is absent
The project context requires querying supported PID bitmaps and showing unsupported values as unavailable. The current UI sends `010C`, `0105` and `010D` unconditionally. It does not query `0100` / subsequent supported-PID ranges.

#### A10. Module voltage is listed in the plan but not implemented
The context lists PID `0142` as an initial candidate when supported. No voltage request or decoder is present.

#### A11. Only stored DTC Mode 03 is exposed
The context proposes Modes 03, 07 and 0A, and considers Mode 02 freeze-frame. Current UI only sends `03`. This is a known scope gap, not necessarily a defect for the first vertical slice.

#### A12. No test target or fixtures are present
No parser tests, transport tests, recorded ELM response fixtures, Xcode project/workspace or package manifest were present in the reviewed repository paths. The four Swift files alone are not a complete buildable iOS project.

#### A13. UI conflates “not read” with “no DTCs”
When `dtcs` is empty, the UI says codes have not been read or no faults were found. These are different states and should be represented separately (not queried / query successful with zero codes / query failed / unsupported).

#### A14. No persistence or session history
Local storage for vehicle profile, diagnostic sessions and DTC history is in the project context, but not implemented in the prototype.

## Positive observations

- The app starts with a read-only command set; no Mode 04 clear command or ECU write operation is exposed.
- The UI is simple and separates connection, live data, DTC and log areas.
- The basic PID formulas used are standard: RPM = (256*A + B)/4; coolant temperature = A - 40 °C; speed = A km/h. Response validation still needs correction.
- Wi-Fi/TCP via Network.framework matches the chosen adapter direction.
- The code labels the starter as a prototype and warns that real adapter/vehicle testing remains necessary.

## Recommended repair order

1. Fix and unit-test the RPM parser bounds check.
2. Introduce typed ELM response framing/parsing; classify adapter errors before byte decoding.
3. Replace the current mutable continuation/queue design with an actor or rigorously queue-confined transport state machine.
4. Add command/connect timeouts, cancellation, buffer limits and deterministic disconnect/reconnect behavior.
5. Add parser fixture tests (RPM, coolant, speed, voltage, Mode 03 DTC).
6. Add supported-PID discovery and show unsupported values as unavailable.
7. Improve UI state model for not queried / success-empty / failure / unsupported.
8. Add a real Xcode project and Local Network permission configuration; build on Mac/Xcode.
9. Validate against the actual Wi-Fi ELM327 and Camry while parked; record adapter identity, IP/port, AT responses and raw ECU responses.

## Validation status

| Check | Status |
|---|---|
| Source files fetched from GitHub | Passed |
| Static source review | Completed |
| Swift compilation | Not run — no Xcode build environment available |
| Unit tests | Not present / not run |
| iOS simulator | Not run |
| Physical iPhone | Not tested |
| Wi-Fi ELM327 | Not tested |
| Toyota Camry ECU | Not tested |

## Decision

Treat the current branch as an initial source prototype only. Do not claim it is buildable, reliable or compatible with the user's exact vehicle until the listed fixes and validation steps are completed.

## Stage 3.1 addendum — build infrastructure, tests and concurrency audit

Scope: source after the Stage 3 layer refactor plus Stage 3.1 additions. Review type: static source inspection only. No Xcode, compiler, simulator, iPhone, ELM327 adapter or vehicle was available. Nothing in this addendum claims that the project builds or that tests pass.

### Build and test configuration

- `project.yml` is the source of truth for the generated Xcode project. It defines the `CamryDiag` application target, an explicit `CamryDiag` scheme and the `CamryDiagTests` unit-test target.
- `CamryDiag/Info.plist` includes `NSLocalNetworkUsageDescription` and `NSAllowsLocalNetworking`.
- Bundle identifier and development team are intentionally not stored in the repository. `CAMRYDIAG_BUNDLE_IDENTIFIER` and `CAMRYDIAG_DEVELOPMENT_TEAM` must be supplied locally.
- `CODE_SIGNING_ALLOWED` defaults to `NO` so simulator tests can be configured without credentials. Device installation requires an explicit local override.
- `ENABLE_TESTABILITY` is enabled so tests can use `@testable import CamryDiag`.
- `Core/OBD/OBDParserFixtures.swift` is excluded from the app target and compiled into the test target with `@testable import CamryDiag`. Fixture provenance is not claimed as a real vehicle capture; these are explicit response fixtures for deterministic parsing tests.
- No new vehicle-specific PID or ECU capability was introduced.

### Command queue limit

- `ELM327Client.maxQueuedCommands` is `8`.
- `ELM327Client.canEnqueue(queuedCount:)` rejects a new command when eight commands are already waiting.
- Overflow resumes with `ELMError.queueFull`, which `DiagnosticsUseCase` maps to `DiagnosticFailure.busy`.
- `processBufferedResponsesLocked()` now defers `startNextCommandLocked()` until buffer mutation is complete, avoiding re-entrant mutation of `receiveBuffers`.
- The limit is an implementation safeguard for basic ELM327 adapters. It is not a claim about adapter, ECU or vehicle capability.

### Endpoint and command safety

- `ELMEndpointValidator.isAllowed(host:)` accepts only loopback, link-local, RFC1918 IPv4, unique-local/link-local IPv6 and `.local` hostnames. Public hosts are rejected before `NWConnection` is created.
- `NSAllowsLocalNetworking` is present for local network privacy behavior; it is not treated as a network scope restriction for Network.framework.
- `ELM327Client.send(_:)` now accepts only the configured OBD commands and fixed read-only AT initialization/info commands. Mode 04 and other unsupported commands are rejected with `ELMError.invalidCommand`.
- The UI no longer ships concrete adapter IP/port defaults.

### Sendable/concurrency audit

- `ELMTransport` now requires `Sendable`. Transport event enums are explicitly `Sendable`, and their callbacks are `@Sendable`.
- `ELMError`, `OBDParseError`, `DiagnosticFailure`, `DiagnosticConnectionState`, `DiagnosticCode`, `LiveDataSnapshot`, `DTCReadState`, `DiagnosticLog`, `LiveDataResult`, `DTCResult`, `OBDCommand`, `ELMFrameClassification`, `ELMExtractedFrame` and fixture data types are explicitly `Sendable`.
- `ELM327Client` remains `@unchecked Sendable`: mutable command/connection state is confined to its serial `queue`, while `@Published` properties are written through `DispatchQueue.main`. This is a static invariant, not a compiler-verified actor guarantee.
- `ELMDiagnosticSession` and `DiagnosticsUseCase` remain `@unchecked Sendable` because they wrap immutable `Sendable` dependencies.
- `DiagnosticsViewModel` and `AppContainer` are `@MainActor`; UI state is main-actor isolated.
- Test doubles are `@unchecked Sendable` and guard mutable state with `NSLock`.
- `withTaskCancellationHandler` closures use `guard let self` before scheduling work on the client queue, avoiding optional-`self` capture ambiguity.
- Known limitation: `SWIFT_STRICT_CONCURRENCY` is set to `minimal`. A future Swift 6 / strict-concurrency cleanup should re-check `connectionStatePublisher`, `Publishers.CombineLatest($isConnected, $status)` and `NWELMTransport.connection`.

### Deferred scope after review

- DTC read failure/unsupported state is not expanded beyond the Stage 3 `.notRead` / `.empty` / `.codes` model. Adding explicit failed/unsupported states changes Domain and UI behavior and is deferred to a scoped follow-up, not silently introduced into Stage 3.1.
- Client-level lifecycle coverage beyond queue overflow, serialization, endpoint and command validation remains limited; timeouts, reconnect and unsolicited-frame integration tests are follow-up work.
- Timing-based waits remain in two queue tests because Xcode/Swift could not be used to replace them with more deterministic hooks in this environment.

### Validation status

| Check | Status |
|---|---|
| XcodeGen project source written | Passed |
| XCTest source files written | Passed |
| `project.yml` YAML parse | Passed via Python `yaml.safe_load` |
| `Info.plist` XML parse | Passed via Python `plistlib.loads` |
| `git diff --check` | Passed; LF/CRLF warnings only for `CamryDiagApp.swift` and `README.md` |
| `xcodegen generate` | Not run — XcodeGen unavailable in this environment |
| Swift build | Not run — Swift/Xcode unavailable in this environment |
| XCTest execution | Not run — Xcode unavailable in this environment |
| Simulator / iPhone / ELM327 / Camry | Not tested |

## Stage 3.2 addendum — CI verification and closeout (26.11.2026)

Scope: verification of the published commit `fa0d643a7d23cba74c001349b58482c4e9caa75e` in GitHub Actions run `45872011030` (`https://github.com/strim-cmd/CamryDiag/actions/runs/45872011030`, job `140089545277`). This addendum does not rewrite the initial static review or the Stage 3.1 addendum.

Confirmed from CI artifacts and GitHub API:
- `Build application for iOS Simulator`: PASS; `xcodebuild-build.log:848` contains `** BUILD SUCCEEDED **`; no compile errors found in uploaded logs.
- Bundle metadata: confirmed indirectly. `ProcessInfoPlistFile` processed `CamryDiag/Info.plist` into `CamryDiag.app/Info.plist` with build-setting expansion (`xctest.log:53-55`); AppIntents processors received resolved `--bundle-identifier` and `--binary-file` arguments (`xctest.log:165`, `:175`); `CamryDiag.app/CamryDiag` was linked and used (`xctest.log:154-156`, `:165`, `:171`); simulator installation succeeded with no `MissingBundleID` or `MissingBundleExecutable`.
- Caveat: the raw final `.app/Info.plist` was not uploaded as an artifact. This is not a direct `plutil`-style dump of the built file.
- Simulator installation: PASS; app launched and tests ran.
- XCTest: PASS; `xctest.log:260` reports `Executed 25 tests, with 0 failures (0 unexpected)`; `xctest.log:270` reports `** TEST SUCCEEDED **`; 25 executed, 25 passed, 0 failed; skipped count was not separately reported in the text logs.
- Suite results: `OBDParserFixtureTests` 6/6, `ELMProtocolTests` 3/3, `ELM327ClientQueueTests` 5/5, `ELMEndpointValidatorTests` 3/3, `DiagnosticsUseCaseTests` 6/6, `DomainStateTests` 2/2.

Remaining warnings recorded as backlog, not fixed by Stage 3.2:
- Swift 6 concurrency warnings in `CamryDiagTests/FakeDiagnosticSession.swift:66,69,74,76,80,82,87,90`, duplicated for both architectures in `xcodebuild-build.log`.
- `Metadata extraction skipped. No AppIntents.framework dependency found.` in `xcodebuild-build.log:792,826` and `xctest.log:167,177`.
- Node.js 20 deprecation warning plus `DEP0040` and `DEP0169` during artifact upload.
- XcodeGen version pinning: completed outside Stage 3.2; CI now pins `2.49.0` by release URL and SHA256.

Decision at that time: STAGE 3.2 — GO / COMPLETED. No physical iPhone, Wi-Fi ELM327 or Camry claim is made. Later Stage 4.x and Stage 5.0 work is described in `PROJECT_CONTEXT.md`.
