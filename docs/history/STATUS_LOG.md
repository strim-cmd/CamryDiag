# CamryDiag - Historical Status Log

Superseded status, evidence and stage history. This file is not loaded
automatically. Current state lives in `../DEVELOPMENT_STATE.md`; stable
decisions live in `../PROJECT_CONTEXT.md`.

Earlier Stage 3.x evidence remains in `README.md` and `CODE_AUDIT.md`.
Historical details moved here are preserved verbatim; do not rewrite them
without recording the replacement decision.

## 2026-12-01/02 - Stage 5.2 closeout, CI packaging and adapter hardening

- `c3b3b9f` "fix: preserve negative responses and connection event order":
  Stage 5.2 remediation; GitHub Actions run `46627073258` succeeded.
- `8cafcab` "ci: package unsigned iPhone build": run `46629214037` failed.
- `d528812` "ci: build only app target for iPhone package": run `46631260475` failed.
- `c75f4bc` "ci: add app-only iPhone build scheme": run `46634279077` succeeded.
- `1d82c93` "fix: include invalid adapter bytes in diagnostics": run `46643335279` succeeded.
- `72ba8dd` "fix: tolerate ATZ response noise": run `46673302160` succeeded;
  the run log reports `Verified 319 executed XCTest cases across 23 suites`
  and `Created unsigned iPhone IPA`. PR run `46673320424` also succeeded.
- Run conclusions above were read from GitHub Actions on 2026-12-02. Only the
  `72ba8dd` log was inspected for test counts.
- No real Camry session, adapter IP/port, ATI/ATDP output or supported-PID
  result is recorded in this repository as of this date.

## Moved verbatim from PROJECT_CONTEXT.md (snapshot 2026-12-02, commit 72ba8dd)

## Previously generated starter code — unverified
A CamryDiag_Starter.zip was prepared in the prior ChatGPT conversation, containing a minimal SwiftUI screen, ELM327 TCP client and basic OBD parser. Its presence in this repository is not confirmed. Locate it if available; otherwise ask the user to provide it. Do not assume it compiles or works.

Audit particularly:
- TCP connection lifecycle and receive-loop timing.
- Request/response serialization and association.
- TCP fragmentation and > prompt framing.
- ELM responses with/without headers, spaces and multiple ECU responses.
- DTC decoding and response length validation.
- Timeouts, cancellation, reconnect and continuation safety.
- Swift concurrency / MainActor correctness.
- iOS Local Network permission.
No physical adapter or vehicle test has been reported.

## Agents / OpenCode
The historical planning source referenced https://github.com/msitarzewski/agency-agents and a 147-agent inventory. That inventory is historical and does not describe the public project.

The public Git tree contains one installed project-specific agent:
- `.opencode/agents/automotive-diagnostics-engineer.md`

Eight previously vendored Agency agents are excluded from the public Git tree and are preserved only in an external local backup. Do not recreate or re-add them.

`automotive-diagnostics-engineer.md` is project-specific: it covers OBD-II / ELM327 / SAE J1979 and Toyota-specific research boundaries, distinguishes verified facts from hypotheses, and must not fabricate Toyota PIDs or claim generic OBD-II can access ABS/SRS/TCM.

## Development workflow
1. Product requirements and MVP boundary.
2. Architect inspects repository and proposes architecture/ADRs.
3. Automotive specialist validates protocol assumptions and defines testable requirements.
4. Mobile developer implements small vertical slices.
5. QA creates/runs tests with known response fixtures.
6. Code reviewer checks changes.
7. Reality checker verifies claims against actual build/test output and later hardware tests.

Do not have multiple agents edit the same files concurrently. Research/review can run in parallel; implementation/integration should be serialized. No agent may claim compatibility with this Camry until supported by reproducible tests and, for hardware behavior, actual adapter/vehicle testing.

## Environment and boundaries (historical initial handoff)
The workspace path and CI availability are superseded by “Current status” below.
- User develops on Windows with OpenCode and Git Bash or WSL.
- Omnia is a separate project. Do not modify Omnia or its configuration.
- User has not confirmed access to a Mac with Xcode. This is a blocker for native iOS build/sign/install if no Mac or cloud Mac is available.
- Actual CamryDiag absolute Windows path is not confirmed. Do not assume C:\\projects\\CamryDiag; inspect workspace.
- Exact OpenCode version and installed agent filenames are unknown.

## Current status — Stage 5.1 audit / Stage 5.2 in progress (01.12.2026)

Stage 5.0 is verified on GitHub Actions run `46607281923` for commit `bcfec90c8734adcb0fa5cfc5ddf33c0c64e417dc`: iOS Simulator build passed and 319 XCTest cases across 23 suites passed. The local and GitHub `opencode/setup` refs point to this commit. No physical iPhone, Wi-Fi ELM327 or Camry test has been performed.

Stage 5.1 read-only readiness audit is complete. Stage 5.2 remediation is in progress in the local working tree: preserve full ECU negative-response frames through the ELM error path and process connection-state events inline on the serial main queue. These local changes are uncommitted and have not been built or tested; CI evidence above applies to the base commit only. Next acceptance requires CI for the remediation, followed by a controlled first iPhone/adapter connection after adapter model, IP/port and signing setup are confirmed.

## Historical status — Stage 4.2 closeout (27.11.2026)
STAGE 4.2 — GO / COMPLETED. Verified implementation commit `5f48f80fc0acf60bfa0da9a3affe63c56f4a8910` on branch `opencode/setup`, CI run `45943205539`: https://github.com/strim-cmd/CamryDiag/actions/runs/45943205539.

Confirmed CI evidence:
- Build for iOS Simulator: PASS.
- XCTest: PASS; 63 executed, 63 passed, 0 failures.
- Required suites: `DiagnosticsUseCaseTests` 6/6, `DomainStateTests` 3/3, `ELM327ClientQueueTests` 5/5, `ELMEndpointValidatorTests` 3/3, `ELMInitializationTests` 17/17, `ELMProtocolTests` 3/3, `OBDParserFixtureTests` 7/7, `PIDBitmapParserTests` 11/11, `PIDDiscoveryTests` 8/8.
- CI gate `EXPECTED_XCTEST_COUNT` updated to 63.

Stage 4.1 was completed first with commits `30bdea3`, `128f03d`, `0437457`, `e2eeab2` and CI run `45895317822`: 42 tests, 0 failures. Stage 4.2 then added generic Mode 01 supported-PID discovery without Toyota-specific diagnostics.

Implemented layers are `Core/Transport`, `Core/ELM327`, `Core/OBD`, `Domain`, `Application` and `Presentation`; no `Persistence` layer exists yet. Current read-only OBD-II support covers Mode 01 PIDs `010C`, `0105`, `010D`, generic supported-PID bitmap discovery (`0100`–`01E0`) and Mode 03 stored DTCs. Discovered PID support is held in a typed in-memory cache; live-data refresh skips only PIDs confirmed unsupported by a processed bitmap. No physical iPhone, Wi-Fi ELM327 or Camry validation has been reported.

Technical backlog recorded, not fixed here: Swift 6 concurrency warnings in fake transport/test code; AppIntents metadata warnings; Node.js 20 deprecation; uploading final `.app/Info.plist` as a CI artifact; real ELM327/vehicle validation. XcodeGen is pinned to `2.49.0` in CI.

Workspace path is confirmed as `C:\Users\<local-user>\Desktop\CamryDiag\CamryDiag`. macOS CI is available through GitHub Actions; availability of a user-controlled Mac for signing/installing on iPhone remains unconfirmed.

## Historical status — Stage 4.5 closeout and Stage 4.6 remediation (27.11.2026)
Stage 4.3 was verified by CI run `45949118906` (97 XCTest cases). Stage 4.4 was verified after two CI runs: `45964105886` failed at build, then `45964865196` passed with 133 executed XCTest cases, 0 failures, 14 suites. Stage 4.4 final HEAD is `b99b5deafed7fb6624571a16da8be57e88931921`.

Stage 4.5 is closed and verified by CI run `45982156844` (https://github.com/strim-cmd/CamryDiag/actions/runs/45982156844): build and XCTest passed with 177 executed cases, 0 failures, 16 required suites. Final Stage 4.5 HEAD is `ed06116ae28d0cc030e066a7f97f1da27034ca48`, matching `origin/opencode/setup`, with a clean working tree at that point.

Stage 4.5 implemented generic OBD-II Mode 02 freeze-frame support for frame numbers `00`–`FF`: exact read-only commands `02 PID FRNO`, strict positive-response parsing (`42 PID FRNO …`), separate frame isolation, Mode 02 PID bitmap handling for PIDs `05`, `0C`, `0D`, and Mode 02 PID `02` DTC association only when the response contains a non-zero DTC; the decoded DTC is labeled with the stored-service category as a conservative assumption, not a Toyota-specific claim. Per-parameter support and read states remain separate (`supported`/`unsupported`/`unknown`; `notRead`/`success`/`unavailable`/`failed`); no live-data value is used as fallback. ECU source remains unknown because headers are disabled (`ATH0`).

Mode 02 format was validated against SAE J1979 2002/2005/2017 references and the ELM327 datasheet; conflicting secondary examples were not adopted. All test responses are synthetic; no real Camry, Wi-Fi ELM327 or captured adapter response has been tested. Toyota enhanced diagnostics, ABS/SRS/transmission/body modules, Mode 04 and ECU writes remain out of scope.

Stage 4.6 is closed and verified by CI run `46173735894` (https://github.com/strim-cmd/CamryDiag/actions/runs/46173735894): build and XCTest passed with `230` executed cases, `230` passed, `0` failures, `0` skipped, all `19` suites and `.xcresult` verification. Final Stage 4.6 HEAD is `7c951985469681cb6829f050b6eaf1e2bdc8e7e4`, matching `origin/opencode/setup`. The final independent audit verdict was `CONDITIONAL`; remediation added session generations and stale-result rejection, in-progress/not-attempted states, per-category DTC and Freeze Frame evidence, ECU raw-response preservation, Presentation formatting, exact connect-failure classification, canonical initialization-issue deduplication, live-data unit suppression and result-bundle CI verification.

Stage 5.0 is implemented and committed in the rewritten local history. It adds versioned structured events, a protocol-based logger, JSONL local persistence with rotation/retention/repair, instrumentation across ELM327/use case/ViewModel, a Presentation log viewer with filtering, detail, refresh, clear confirmation and JSON Share Sheet export, plus four XCTest suites. The workflow inventory was updated from `230` tests across `19` suites to `282` tests across `23` suites, then to `302` tests across `23` suites after the consistency/privacy remediation, and to `319` tests across `23` suites after the final consistency fix and Critical/High remediation. That remediation replaced in-flight write cancellation with staged writes and atomic full-snapshot publication, added overflow-safe sequence exhaustion with explicit clear failure, deferred commits during clear and replayed them in sequence order, preserved recoverable content through repair, and sanitized error detail, ELM status, report fields, UI-facing log text, export bytes and additional secret/endpoint patterns before logs, reports and UI. The final consistency fix linearized clear/read by enqueueing on the coordination queue before releasing the store lock (with no dead fence), reported non-blocking storage failures through a typed `DiagnosticLogStorageError` queue, made the sequence-boundary test deterministic, sanitized adapter-controlled identification/protocol text before UI/report state, and closed Basic-auth, scheme-less userinfo, single-label host:port, quoted and multiline sanitizer gaps. A subsequent audit remediation removed inline `await` from XCTest autoclosures, removed the multiline sanitizer continuation that could consume adjacent OBD payloads, made regex construction failures fail closed, moved the clear test hook outside the store lock, and preflights injected deletion failures before any log file is removed. The Critical/High remediation then fixed the remaining multiline async XCTest assertion and moved the adapter-controlled sanitizer test into its XCTestCase, replaced per-file deletion with an atomic working-directory rename to a same-filesystem tombstone plus typed cleanup failure reporting and startup recovery, made retention metadata/deletion failures fail closed with typed storage errors, added bounded storage-error and rotation-metadata regression tests, and added `Scripts/check_dependency_direction.py` with a CI gate and synthetic forbidden-import self-test. A follow-up review fix gated staged writes while a clear is pending, requeued still-current events whose staging write fails during the switch, restored staging files in the rollback-failure path, scoped tombstones to the working-directory identity, made cleanup counts retryable, and added retention-time and other-store tombstone regression tests.
 Stage 5.0 CI verification is recorded above. The Windows workspace has no native `xcodebuild`; simulator build and XCTest evidence therefore comes from GitHub Actions. Architecture, storage, retention, linearization point, atomic-publication tradeoff and sanitizer limitations are documented in `CamryDiag/Documentation/DiagnosticLogging.md`.

### Accepted technical debt — A3 Domain-to-Core OBD type dependency
Moving the shared OBD types into `Domain` is not a small, safe Stage 4.6 change and is accepted as technical debt, not reported as fixed. The definitions remain in `CamryDiag/Core/OBD/OBDPIDRange.swift:3`, `CamryDiag/Core/OBD/OBDParameterMetadata.swift:3`, `CamryDiag/Core/OBD/OBDParameterMetadata.swift:42` and `CamryDiag/Core/OBD/OBDLiveDataDecoder.swift:37`; `OBDDecodedValue` is declared in the same file as decoder logic, so extraction would split Core behavior and affect all layers. Exact remaining Domain references are `CamryDiag/Domain/PIDSupportModels.swift:84` (`OBDPIDRange`), `CamryDiag/Domain/PIDParameterModels.swift:23` (`OBDDecodedValue`), `:39` (`OBDParameterID`), `:40` (`OBDPIDMetadata`), `CamryDiag/Domain/FreezeFrameModels.swift:27` (`OBDDecodedValue`), `:40` (`OBDParameterID`), `:42` (`OBDPIDMetadata`), `:81` (`[OBDParameterID: FreezeFrameParameter]`) and `CamryDiag/Domain/DiagnosticModels.swift:51,57` (`[OBDParameterID: PIDParameterReading]`). Architectural impact is structural rather than a current module cycle: all seven Domain files import only `Foundation`, and `project.yml:40-44` compiles the layers into one app target. Deferred to avoid a broad file move or architecture rewrite during Stage 4.6. Resolve in a dedicated stage with explicit module boundaries, or with a narrow Domain-owned mirror type only after tests pin the current public shapes and CI remains green. H6 is partially mitigated by `Scripts/check_dependency_direction.py`, which gates forbidden layer imports in the single-target layout and self-tests a synthetic `Domain -> Presentation` import; it does not detect type-level coupling because all layers compile into one app target.

## Stage 5.3 — Vehicle profile lifecycle (2026-12-03)
Stage 5.3.1 added the vehicle-profile domain model and 9 validation tests; commit `19ccde36803919f6c435315299891993e3f7445a`.

Stage 5.3.2 added the Application storage port, versioned JSON persistence, atomic writes and explicit storage errors, plus 7 store tests; commit `8a0591e81b8630b1c00a3eb073bd0ac8dfffa02e`. CI for that commit passed `335` XCTest across `25` suites.

Stage 5.3.3 added `VehicleProfileUseCase`, wired the profile store through `AppContainer` with injectable dependencies, and added 7 composition tests; commit `09d3f0f962b8cb68110368575d4ebfa48325d119`. GitHub Actions run `46921104690` passed `342` XCTest across `27` suites with 0 failures and created the unsigned IPA.

Stage 5.3.4 is ACCEPTED at commit `763223ea59a3c25389e7961607d9b43ac2a0e956`. It adds `VehicleProfileViewModel` with `loading`/`empty`/`loaded`/`failed`, one-time loading, reload and save handling, wires it through `AppContainer`, `CamryDiagApp` and the dynamic `ContentView` vehicle card, and adds 11 lifecycle tests plus one `AppContainer` injection test. GitHub Actions run `47046519629` passed `354` XCTest across `28` suites with 0 failures, iOS build SUCCESS, and created the unsigned iPhone IPA. Domain, Persistence, OBD/ELM327, PID discovery, decoding, reporting, `DiagnosticLogViewModel`, `.opencode/agents/` and OmniRoute were not changed.

At the Stage 5.3.5.1 acceptance point, Stage 5.3.5.2 had not started. Stage 5.3.5.1 is ACCEPTED at implementation commit `e13a9a3ed4000fe312b60a64832dc3c8de63e476`, which adds `VehicleProfileDraft`, 21 tests and the 375/29 CI inventory. GitHub Actions run `47064694881` passed 375/375 XCTest across 29 suites with 0 failures and 0 skipped, `VehicleProfileDraftTests` 21/21, iOS build SUCCESS, and an unsigned iPhone IPA validated as a ZIP (626605 bytes; no `_CodeSignature` or embedded `mobileprovision`; executable and `Info.plist` present). The IPA is not signed and is not ready for installation. A separate docs-only acceptance follow-up records this status; it is not part of the implementation commit.

Stage 5.3.5.2 Vehicle creation from empty state is ACCEPTED at commit `0d5c5a0ecccdd952e4edccf77a996fb5707c771e`. It adds `VehicleProfileEditorView`, an empty-state “Добавить автомобиль” sheet, editor draft/field-error/save handling in `VehicleProfileViewModel`, and `VehicleProfileEditorTests` (17 tests). Save guards require the empty editor state, preventing the create flow from overwriting an existing profile. GitHub Actions run `47179935485` passed 392/392 XCTest across 30 suites, `VehicleProfileEditorTests` 17/17, iOS Simulator build SUCCESS, and unsigned IPA build SUCCESS. The IPA is unsigned and not ready for installation.

Stage 5.3.5.3 Vehicle profile editing is ACCEPTED at commit `d6a21ad7c1ac07e6e4130bb8a68b7b09e7557219`. It adds a loaded-card edit action using the existing `VehicleProfileEditorView` sheet, prefilled `VehicleProfileDraft(profile:)`, source-preserving saves, injected-clock `updatedAt`, stale-save rejection after reload, and validation/storage failure handling that keeps the sheet and draft open. `VehicleProfileEditorTests` grows from 17 to 28 tests; the CI inventory is updated to 403 XCTest across 30 suites. GitHub Actions run `47272562787` passed 403/403 XCTest across 30 suites, `VehicleProfileEditorTests` 28/28, iOS Simulator build SUCCESS, and unsigned IPA build SUCCESS. The IPA is unsigned and not ready for installation.

Stage 5.3.5.4 Vehicle profile persistence coverage is ACCEPTED at commit `2ab6ae3ffe11d63e349839a1f6d3315fb037b6d3`. It adds 8 tests with no production-source changes: failed-save JSON preservation and read-failure errors in `VehicleProfileStoreTests` (9 total), restart persistence and error propagation in `AppContainerTests` (7 total), and retry-with-updated-draft in `VehicleProfileEditorTests` (30 total). GitHub Actions run `47276687817` passed 411/411 XCTest across 30 suites, `VehicleProfileEditorTests` 30/30, iOS Simulator build SUCCESS, unsigned IPA build SUCCESS, and a valid `.xcresult` bundle. The downloaded IPA contained `Payload/CamryDiag.app/CamryDiag` and `Info.plist` with no `_CodeSignature` or embedded `mobileprovision`. The IPA is unsigned and not ready for installation.

Stage 5.3.5.5 Vehicle profile deletion is ACCEPTED at commit `163c31234cc91b1f2b8ed328e4e9e85df952d70e`. It adds deletion of the single saved profile: a destructive "Удалить автомобиль" action and system confirmation alert on the loaded card, ViewModel deletion/confirmation/error state with reentry blocking, idempotent missing-file deletion, and typed `.deleteFailed` errors. The 13 new tests cover store success/missing-id/failure, use-case forwarding, ViewModel confirmation/cancel/success/error/reentry and restart-as-empty; suite totals are `VehicleProfileStoreTests` 12, `VehicleProfileUseCaseTests` 7, `VehicleProfileViewModelTests` 18 and `AppContainerTests` 8. GitHub Actions run `47281334314` passed 424/424 XCTest across 30 suites, `VehicleProfileEditorTests` 30/30, iOS Simulator build SUCCESS, unsigned IPA build SUCCESS, and a valid `.xcresult` bundle. The downloaded IPA contained `Payload/CamryDiag.app/CamryDiag` and `Info.plist` with no `_CodeSignature` or embedded `mobileprovision`. The IPA is unsigned and not ready for installation.

## Stage 5.3.6.0 — Diagnostic log concurrency fixture (2026-12-04)
Diagnostic log concurrency fixture stabilization is ACCEPTED at commit `64969e26ca2411e4a5396e8743756bee4f41e5f8` (`test: stabilize diagnostic log concurrency fixture`). The change is limited to `CamryDiagTests/DiagnosticLogStoreTests.swift`: a shared 15-second fixture synchronization timeout replaces the 2-second entry wait that expired under slow CI. Production code, assertions, test semantics, other tests, Vehicle Profile code and workflow behavior were not changed.

GitHub Actions run `47287399574` (workflow_dispatch, verified SHA `64969e26ca2411e4a5396e8743756bee4f41e5f8`) passed: 424/424 XCTest across 30 suites, 0 failures; `DiagnosticLogStoreTests.testClearDuringStalledWriterUsesDeterministicGeneration` passed in 4.963 s; iOS Simulator build, unsigned IPA build/upload and `.xcresult` verification succeeded. Push and pull-request runs for the same SHA also passed. The unsigned IPA is not installable. The docs-only acceptance update is separate from the implementation commit.

## Immediate next actions (historical, from initial handoff)
1. Inspect current workspace and report actual path.
2. Check root files, source tree, .opencode/agents/.
3. Inventory installed agents: filename, frontmatter description, mode, permissions/model if present; public tree contains one project-specific agent.
4. Map suitable actual installed agents to the proposed roles.
5. Preserve the existing project-specific automotive specialist; do not recreate excluded Agency agents.
6. Create/update root AGENTS.md and keep this PROJECT_CONTEXT.md as detailed handoff.
7. Audit any starter Swift code before reuse.
8. Produce architecture and implementation plan before broad code changes.
9. Confirm Mac/Xcode access and exact ELM327 model/IP/port before hardware testing.


## First instruction to a fresh OpenCode session
Read this file completely. Inspect the workspace and agent directory. Report (a) what exists, (b) what is missing, (c) confirmed facts vs assumptions, and (d) the smallest safe next step. Do not modify files until the inspection report is presented.
