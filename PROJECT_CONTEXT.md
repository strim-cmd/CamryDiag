# CamryDiag — Project Context / Handoff

Purpose: transfer the relevant decisions from the ChatGPT planning conversation into OpenCode. Read this before changing code.

## Project goal
Build a personal-use native iPhone OBD-II diagnostic app for:
- Vehicle: Toyota Camry, model year 2013, 2.0 L.
- Adapter: Wi-Fi ELM327.
- Platform: iPhone / iOS.
- Working name: CamryDiag (provisional).
- Not a commercial product. No accounts, ads, subscriptions or mandatory cloud service.
- Core diagnostics should work offline.
- Do not operate the app while driving.

Unknown vehicle details: exact engine code, market/trim, VIN/ECU variant. Unknown adapter details: manufacturer, firmware, IP and TCP port. Never guess these.

## Agreed technical direction
- Swift + SwiftUI.
- Apple Network framework (NWConnection) for TCP to the Wi-Fi ELM327.
- Configurable adapter IP/host and TCP port; defaults vary by adapter.
- Local storage for vehicle profile, diagnostic sessions and DTC history.
- Optional AI explanations later; core scanner must not depend on AI or internet.
- iPhone does not support classic Bluetooth SPP commonly used by many ELM327 Bluetooth adapters; Wi-Fi was selected.
- Handle iOS Local Network permission.

## Proposed MVP
1. Connect/disconnect to configurable ELM327 TCP endpoint.
2. Initialize and identify adapter; display connection status and errors.
3. Read standard OBD-II data:
   - Mode 01: current powertrain live data.
   - Mode 03: stored DTCs.
   - Mode 07: pending DTCs.
   - Mode 0A: permanent DTCs, if supported.
   - Mode 09: vehicle information, where supported.
   - Consider Mode 02 freeze-frame in MVP/next increment.
   - Mode 04 clear/reset only after explicit confirmation and saving the pre-clear report.
4. Initial PIDs: 010C RPM, 0105 coolant temperature, 010D speed, 0142 control-module voltage if supported.
5. Query supported-PID bitmaps. Unsupported must be shown as unavailable, never as zero.
6. UI: vehicle/connection overview, live dashboard, DTC list, live data/graphs, history, adapter settings.

ABS, SRS, transmission, body modules and Toyota enhanced diagnostics are out of generic OBD-II MVP. Access requires separate vehicle/ECU-specific research and validation. Standard OBD-II does not guarantee access to those modules.

## Architecture proposal (not ratified)
Separate layers for:
- SwiftUI presentation
- TCP transport
- ELM327 session/protocol
- OBD-II command catalogue
- Response framing/parser
- Supported PID discovery
- DTC decoding/database
- Vehicle profile
- Local history
- Tests with captured ELM/ECU response fixtures

Earlier folder sketch: App, Core (ELM327Client, commands, parser, connection manager), Models (Vehicle, DiagnosticCode, LiveParameter), Features (Dashboard, Diagnostics, LiveData, Settings), Resources (DTC database). Architect should review before implementation.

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

## Open questions — do not guess
- Camry engine code, market/trim and ECU details.
- ELM327 manufacturer/model/firmware, IP and TCP port.
- User-controlled Mac/Xcode availability for signing and iPhone installation.
- Whether starter archive/source is present locally.
- Exact OpenCode version.
- Whether adapter is genuine or clone and which AT commands it supports.

## First instruction to a fresh OpenCode session
Read this file completely. Inspect the workspace and agent directory. Report (a) what exists, (b) what is missing, (c) confirmed facts vs assumptions, and (d) the smallest safe next step. Do not modify files until the inspection report is presented.

## Open-source preparation decisions
- Original CamryDiag source code is licensed under MIT in `LICENSE`; no broader third-party license claim is made.
- Personal data was removed from rewritten local Git history; publishing refs use neutral `strim-cmd` GitHub noreply identity and neutral local path placeholders.
- Eight previously vendored Agency agents are excluded from the public Git tree and preserved only in an external local backup; do not recreate them.
- `.opencode/agents/automotive-diagnostics-engineer.md` is retained as a project-specific agent after provenance, PII and third-party-content review.
- CI pins Xcode `16.4` and XcodeGen `2.49.0` by release URL and SHA256; no Homebrew version pinning is used because `brew pin` does not pin an install version.
- No push, GitHub visibility change or default-branch change is authorized for this preparation stage.
