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

## The Agency / OpenCode
Repository cloned by user: https://github.com/msitarzewski/agency-agents

User reports 147 agents installed in project from these categories:
- engineering: 66
- product: 6
- project-management: 7
- testing: 9
- specialized: 59
Total: 147.

Actual filenames, agent IDs, descriptions and modes have NOT yet been inventoried. Inspect .opencode/agents/ and each agent's Markdown frontmatter before invoking. Never invent agent IDs.

Previously suggested roles to map against actual installed agents:
- Software Architect
- Mobile App Builder / iOS Developer
- Code Reviewer
- Product Manager
- Project Shepherd
- Reality Checker
- Test Results Analyzer
- Agents Orchestrator
- Codebase Archaeologist

These were suggestions, not confirmation that exact files exist. Consider creating a custom automotive-diagnostics-engineer only after checking for overlap. It should know OBD-II / ELM327 / SAE J1979 and Toyota-specific research, and must distinguish verified facts from hypotheses. It must not fabricate Toyota PIDs or claim generic OBD-II can access ABS/SRS/TCM.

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

## Current status — Stage 3.2 closeout (26.11.2026)
STAGE 3.2 — GO / COMPLETED. Branch `opencode/setup`, HEAD `fa0d643a7d23cba74c001349b58482c4e9caa75e`, CI run `45872011030`: https://github.com/strim-cmd/CamryDiag/actions/runs/45872011030.

Confirmed CI evidence:
- Build: PASS.
- Simulator installation: PASS; no `MissingBundleID` or `MissingBundleExecutable`.
- XCTest: PASS; 25 executed, 25 passed, 0 failed; skipped count was not separately reported in the text logs.
- Suites: `OBDParserFixtureTests` 6/6, `ELMProtocolTests` 3/3, `ELM327ClientQueueTests` 5/5, `ELMEndpointValidatorTests` 3/3, `DiagnosticsUseCaseTests` 6/6, `DomainStateTests` 2/2.

Caveat: the raw final `.app/Info.plist` was not uploaded as a CI artifact. Bundle metadata was confirmed indirectly via `ProcessInfoPlistFile` processing, AppIntents `--bundle-identifier`/`--binary-file` arguments, the linked `CamryDiag.app/CamryDiag` executable, successful simulator installation and successful test execution.

Actual implemented layers are `Core/Transport`, `Core/ELM327`, `Core/OBD`, `Domain`, `Application` and `Presentation`; no `Persistence` layer exists yet. Current read-only OBD-II support is limited to Mode 01 PIDs `010C`, `0105`, `010D` and Mode 03 stored DTCs. Supported-PID discovery is not implemented. No physical iPhone, Wi-Fi ELM327 or Camry validation has been reported.

Stage 4 is documented only as a proposal in `CamryDiag_Master_Development_Roadmap.md`; Stage 4 implementation is not started.

Technical backlog recorded, not fixed here: Swift 6 concurrency warnings in `CamryDiagTests/FakeDiagnosticSession.swift`; AppIntents metadata warnings; Node.js 20 deprecation; XcodeGen version pinning; uploading final `.app/Info.plist` as a CI artifact; real ELM327/vehicle validation.

Workspace path is confirmed as `C:\Users\<local-user>\Desktop\CamryDiag\CamryDiag`. macOS CI is available through GitHub Actions; availability of a user-controlled Mac for signing/installing on iPhone remains unconfirmed.

## Immediate next actions (historical, from initial handoff)
1. Inspect current workspace and report actual path.
2. Check root files, source tree, .opencode/agents/.
3. Inventory all 147 agents: filename, frontmatter description, mode, permissions/model if present.
4. Map suitable actual installed agents to the proposed roles.
5. Create custom automotive specialist only if no existing agent fits.
6. Create/update root AGENTS.md and keep this PROJECT_CONTEXT.md as detailed handoff.
7. Audit any starter Swift code before reuse.
8. Produce architecture and implementation plan before broad code changes.
9. Confirm Mac/Xcode access and exact ELM327 model/IP/port before hardware testing.

## Open questions — do not guess
- Camry engine code, market/trim and ECU details.
- ELM327 manufacturer/model/firmware, IP and TCP port.
- User-controlled Mac/Xcode availability for signing and iPhone installation.
- Whether starter archive/source is present locally.
- Exact OpenCode version and actual agent IDs.
- Whether adapter is genuine or clone and which AT commands it supports.

## First instruction to a fresh OpenCode session
Read this file completely. Inspect the workspace and agent directory. Report (a) what exists, (b) what is missing, (c) confirmed facts vs assumptions, and (d) the smallest safe next step. Do not modify files until the inspection report is presented.
