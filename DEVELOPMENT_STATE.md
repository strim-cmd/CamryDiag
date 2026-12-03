# CamryDiag — Development State

Last updated: 2026-12-03. Current state only; history lives in `docs/history/STATUS_LOG.md`.

## Branch and verified commit
- Branch: `opencode/setup` (no branch switch performed).
- `HEAD`: `763223ea59a3c25389e7961607d9b43ac2a0e956`, equal to `origin/opencode/setup`.
- `HEAD` verified by GitHub Actions run `47046519629` (2026-12-03): success; `Executed 354 tests, with 0 failures`, `Verified 354 executed XCTest cases across 28 suites`, iOS build succeeded, and `Created unsigned iPhone IPA`.
- Stage 5.3.1 domain model is committed at `19ccde36803919f6c435315299891993e3f7445a`; Stage 5.3.2 persistence is committed at `8a0591e81b8630b1c00a3eb073bd0ac8dfffa02e`; Stage 5.3.3 composition is committed at `09d3f0f962b8cb68110368575d4ebfa48325d119`; Stage 5.3.4 lifecycle is committed at `763223ea59a3c25389e7961607d9b43ac2a0e956`.
- The working tree was clean and synced with `origin/opencode/setup` after the Stage 5.3.4 push; the current uncommitted tree contains the Stage 5.3.5.0 documentation baseline and the Stage 5.3.5.1 draft, tests and CI inventory, while `HEAD` remains `763223ea59a3c25389e7961607d9b43ac2a0e956`.

## Stage 5.3 — Vehicle profile
- Stage 5.3.1 added `VehicleProfile` with validation for required fields, VIN, model year and displacement, plus `VehicleProfileModelTests` (9 tests).
- Stage 5.3.2 added the Application `VehicleProfileStoring` port and `JSONVehicleProfileStore` with versioned JSON, atomic writes and explicit storage errors, plus `VehicleProfileStoreTests` (7 tests).
- Stage 5.3.2 is committed and CI-verified: 335 XCTest cases across 25 suites, 0 failures.
- Stage 5.3.3 added `VehicleProfileUseCase` and wired the profile store through `AppContainer` with 7 tests; committed at `09d3f0f` and CI-verified at 342 XCTest / 27 suites.
- Stage 5.3.4 Vehicle Profile Lifecycle is ACCEPTED at commit `763223ea59a3c25389e7961607d9b43ac2a0e956`: it adds `VehicleProfileViewModel`, the dynamic profile card, `VehicleProfileViewModelTests` (11 tests) and `AppContainerTests` (3 tests). GitHub Actions run `47046519629` passed 354 XCTest across 28 suites with 0 failures, iOS build SUCCESS, and an unsigned iPhone IPA.
- Stage 5.3.5.1 Vehicle Profile Draft is in progress in the working tree: `VehicleProfileDraft`, `VehicleProfileDraftTests` (21 tests) and an updated CI inventory (375 expected XCTest cases across 29 suites). It is uncommitted and not CI-verified.

## Real connection to Camry
- Real hardware smoke test completed on a Wi-Fi ELM327 reporting `ELM327 v1.5`; adapter-reported protocol `ISO 15765-4 (CAN 11/500)`. Details and caveats: `HARDWARE_VALIDATION.md`.
- Initialization succeeded. The second session read 39 supported PIDs across four ranges: `010C` 1357 → 1425.75 RPM, `0105` 16 °C, `010D` 0 km/h.
- Mode 03 returned `4300` (no stored generic DTC); Mode 07 returned `4700` (no pending generic DTC); Mode 0A returned `NO DATA`, so permanent-DTC absence is not confirmed.
- The first session was closed by the adapter after about two minutes; the second completed initialization, PID discovery, live data and DTC reads. A stray `FC` byte appeared in ATZ, but identification and initialization still succeeded.
- This is a generic OBD-II smoke test, not proof of long-duration stability. ABS, SRS, TCM, body modules and Toyota Enhanced Diagnostics were not validated. Vehicle identity remains user-confirmed; the log does not identify the ECU or confirm 1AZ-FE.
- Adapter IP/port and hardware details beyond reported `ELM327 v1.5` were not recorded.

## Current stage and next step
- Current stage: Stage 5.3.4 Vehicle Profile Lifecycle is ACCEPTED; Stage 5.3.5.1 Vehicle Profile Draft is an uncommitted working-tree slice, not accepted or CI-verified.
- Stage 5.3.4 delivered `VehicleProfileViewModel` with `loading`/`empty`/`loaded`/`failed`, one-time loading, reload and save handling; it is wired through `AppContainer` and `ContentView`, with 11 lifecycle tests and one `AppContainer` injection test. OBD/ELM327 behavior, Domain, Persistence and reporting are unchanged.
- Stage 5.3.5.1 added a Presentation-only draft that normalizes form strings, preserves the profile source, delegates validation to the existing Domain model and maps validation errors to form fields, plus 21 tests and CI inventory updates. It does not change Domain, Persistence, Application, AppContainer, `VehicleProfileViewModel`, OBD/ELM327 behavior or reporting.
- Next step: complete local checks, review the uncommitted slice and verify the updated 375/29 inventory in CI before considering Stage 5.3.5.1 accepted; `HEAD` remains `763223ea59a3c25389e7961607d9b43ac2a0e956`.

## Blockers and open checks
- Stage 5.3.4 has no open CI blocker; Stage 5.3.5.1 is implemented only in the working tree and XCTest/CI verification for its 375/29 inventory is pending.
- Adapter vendor/chipset, exact firmware build beyond reported `ELM327 v1.5`, IP address and TCP port are unknown.
- User-controlled Mac/Xcode for signing and iPhone installation is unconfirmed; CI produces an unsigned IPA only.
- Parser/protocol fixtures remain synthetic; the hardware smoke test is documented, but no raw adapter/ECU capture is committed as a fixture.
- Toyota enhanced diagnostics, ABS/SRS/transmission/body-module access and Mode 04 remain unvalidated and are read-only out of scope until explicitly authorized.
- Cause of the first-session disconnect and long-duration/reconnect stability remain uncharacterized.
- Backlog: Swift 6 concurrency warnings in test fakes, AppIntents metadata warnings, Node.js 20 deprecation, final `.app/Info.plist` artifact.
- Accepted technical debt A3 (Domain-to-Core OBD type dependency) is deferred; see `PROJECT_CONTEXT.md`.

## Recent changes
- `763223e`: Stage 5.3.4 vehicle profile lifecycle accepted; CI run `47046519629` passed 354 XCTest / 28 suites with 0 failures and created the unsigned iPhone IPA.
- Working tree: Stage 5.3.5.1 draft, 21 tests, CI inventory and Stage 5.3.5.0 documentation baseline are uncommitted; no CI run exists for this slice.
- `09d3f0f`: add vehicle profile application composition (use case, AppContainer wiring, 7 tests).
- `8a0591e`: add vehicle profile persistence (Application port, JSON store, 7 tests).
- `19ccde3`: add vehicle profile domain model and 9 validation tests.
- `f1b1ba4`: optimize project context and document hardware validation.
- `72ba8dd`: tolerate non-ASCII bytes in ATZ responses and keep raw hex in diagnostics.
- `1d82c93`: include invalid adapter bytes in diagnostics instead of discarding the response.
- `c75f4bc`, `d528812`, `8cafcab`: CI app-only scheme and unsigned iPhone IPA packaging.
- `c3b3b9f`: preserve ECU negative responses and connection-event order (Stage 5.2).
