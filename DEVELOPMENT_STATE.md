# CamryDiag — Development State

Last updated: 2026-12-04. Current state only; history lives in `docs/history/STATUS_LOG.md`.

## Branch and verified commit
- Branch: `opencode/setup` (no branch switch performed).
- Stage 5.3.5.4 implementation `HEAD`: `2ab6ae3ffe11d63e349839a1f6d3315fb037b6d3` (`test: strengthen vehicle profile persistence coverage`), equal to `origin/opencode/setup` before this docs-only acceptance update.
- Implementation commit `e13a9a3ed4000fe312b60a64832dc3c8de63e476` verified by GitHub Actions run `47064694881` (2026-12-03): success; 375/375 XCTest across 29 suites, 0 failures, 0 skipped, `VehicleProfileDraftTests` 21/21, iOS build SUCCESS, and an unsigned iPhone IPA validated as a ZIP.
- Stage 5.3.1 domain model is committed at `19ccde36803919f6c435315299891993e3f7445a`; Stage 5.3.2 persistence is committed at `8a0591e81b8630b1c00a3eb073bd0ac8dfffa02e`; Stage 5.3.3 composition is committed at `09d3f0f962b8cb68110368575d4ebfa48325d119`; Stage 5.3.4 lifecycle is committed at `763223ea59a3c25389e7961607d9b43ac2a0e956`; Stage 5.3.5.1 draft is committed at `e13a9a3ed4000fe312b60a64832dc3c8de63e476`; Stage 5.3.5.2 creation is committed at `0d5c5a0ecccdd952e4edccf77a996fb5707c771e`; Stage 5.3.5.3 editing is committed at `d6a21ad7c1ac07e6e4130bb8a68b7b09e7557219`; Stage 5.3.5.4 persistence coverage is committed at `2ab6ae3ffe11d63e349839a1f6d3315fb037b6d3`.
- The Stage 5.3.5.0 documentation baseline and Stage 5.3.5.1 draft, tests and CI inventory are committed in `e13a9a3`; the follow-up changes only documentation and is not part of the implementation commit.
- Stage 5.3.5.2 is committed at `0d5c5a0ecccdd952e4edccf77a996fb5707c771e` and CI-verified by GitHub Actions run `47179935485`. Stage 5.3.5.3 is committed at `d6a21ad7c1ac07e6e4130bb8a68b7b09e7557219` and CI-verified by run `47272562787`. Stage 5.3.5.4 is committed at `2ab6ae3ffe11d63e349839a1f6d3315fb037b6d3` and CI-verified by run `47276687817`; the implementation working tree was clean and synced with `origin/opencode/setup` before this docs-only acceptance update. This documentation acceptance update is separate from the implementation commit.

## Stage 5.3 — Vehicle profile
- Stage 5.3.1 added `VehicleProfile` with validation for required fields, VIN, model year and displacement, plus `VehicleProfileModelTests` (9 tests).
- Stage 5.3.2 added the Application `VehicleProfileStoring` port and `JSONVehicleProfileStore` with versioned JSON, atomic writes and explicit storage errors, plus `VehicleProfileStoreTests` (7 tests).
- Stage 5.3.2 is committed and CI-verified: 335 XCTest cases across 25 suites, 0 failures.
- Stage 5.3.3 added `VehicleProfileUseCase` and wired the profile store through `AppContainer` with 7 tests; committed at `09d3f0f` and CI-verified at 342 XCTest / 27 suites.
- Stage 5.3.4 Vehicle Profile Lifecycle is ACCEPTED at commit `763223ea59a3c25389e7961607d9b43ac2a0e956`: it adds `VehicleProfileViewModel`, the dynamic profile card, `VehicleProfileViewModelTests` (11 tests) and `AppContainerTests` (3 tests). GitHub Actions run `47046519629` passed 354 XCTest across 28 suites with 0 failures, iOS build SUCCESS, and an unsigned iPhone IPA.
- Stage 5.3.5.1 Vehicle Profile Draft is ACCEPTED at implementation commit `e13a9a3ed4000fe312b60a64832dc3c8de63e476`: it adds `VehicleProfileDraft`, `VehicleProfileDraftTests` (21 tests) and an updated CI inventory (375 XCTest cases across 29 suites). GitHub Actions run `47064694881` passed 375/375 XCTest with 0 failures and 0 skipped, iOS build SUCCESS, and an unsigned iPhone IPA validated as a ZIP. The IPA is not signed and is not ready for installation; the docs-only acceptance follow-up is separate from the implementation commit.
- Stage 5.3.5.2 Vehicle creation from empty state is ACCEPTED at commit `0d5c5a0ecccdd952e4edccf77a996fb5707c771e`: it adds `VehicleProfileEditorView`, an empty-state "Добавить автомобиль" sheet, draft/field error/save handling in `VehicleProfileViewModel`, and `VehicleProfileEditorTests` (17 tests). Save guards prevent create-flow writes outside the empty editor state, so an existing profile is not overwritten through the create flow. GitHub Actions run `47179935485` passed 392/392 XCTest across 30 suites, `VehicleProfileEditorTests` 17/17, iOS Simulator build SUCCESS, and unsigned IPA build SUCCESS. The IPA is not signed and is not ready for installation.
- Stage 5.3.5.3 Vehicle profile editing is ACCEPTED at commit `d6a21ad7c1ac07e6e4130bb8a68b7b09e7557219`. It reuses `VehicleProfileEditorView` and `VehicleProfileViewModel`, adds a loaded-card "Редактировать" action, prefills `VehicleProfileDraft(profile:)`, preserves the original source, updates `updatedAt` via the injected clock, rejects stale saves after a reload, and keeps the editor/draft open on validation or storage errors. `VehicleProfileEditorTests` has 28 tests; GitHub Actions run `47272562787` passed 403/403 XCTest across 30 suites, `VehicleProfileEditorTests` 28/28, iOS Simulator build SUCCESS, and unsigned IPA build SUCCESS. The IPA is not signed and is not ready for installation.
- Stage 5.3.5.4 Vehicle profile persistence coverage is ACCEPTED at commit `2ab6ae3ffe11d63e349839a1f6d3315fb037b6d3`. It adds 8 tests without production-source changes: failed-save preservation and read-failure coverage in `VehicleProfileStoreTests` (9 total), restart persistence/error propagation in `AppContainerTests` (7 total), and retry-with-updated-draft coverage in `VehicleProfileEditorTests` (30 total). GitHub Actions run `47276687817` passed 411/411 XCTest across 30 suites, `VehicleProfileEditorTests` 30/30, iOS Simulator build SUCCESS, unsigned IPA build SUCCESS, and a valid `.xcresult` bundle. The IPA is unsigned and not installable.

## Real connection to Camry
- Real hardware smoke test completed on a Wi-Fi ELM327 reporting `ELM327 v1.5`; adapter-reported protocol `ISO 15765-4 (CAN 11/500)`. Details and caveats: `HARDWARE_VALIDATION.md`.
- Initialization succeeded. The second session read 39 supported PIDs across four ranges: `010C` 1357 → 1425.75 RPM, `0105` 16 °C, `010D` 0 km/h.
- Mode 03 returned `4300` (no stored generic DTC); Mode 07 returned `4700` (no pending generic DTC); Mode 0A returned `NO DATA`, so permanent-DTC absence is not confirmed.
- The first session was closed by the adapter after about two minutes; the second completed initialization, PID discovery, live data and DTC reads. A stray `FC` byte appeared in ATZ, but identification and initialization still succeeded.
- This is a generic OBD-II smoke test, not proof of long-duration stability. ABS, SRS, TCM, body modules and Toyota Enhanced Diagnostics were not validated. Vehicle identity remains user-confirmed; the log does not identify the ECU or confirm 1AZ-FE.
- Adapter IP/port and hardware details beyond reported `ELM327 v1.5` were not recorded.

## Current stage and next step
- Current stage: Stage 5.3.5.2 Vehicle creation from empty state, Stage 5.3.5.3 Vehicle profile editing and Stage 5.3.5.4 persistence coverage are ACCEPTED.
- Stage 5.3.4 delivered `VehicleProfileViewModel` with `loading`/`empty`/`loaded`/`failed`, one-time loading, reload and save handling; it is wired through `AppContainer` and `ContentView`, with 11 lifecycle tests and one `AppContainer` injection test. OBD/ELM327 behavior, Domain, Persistence and reporting are unchanged.
- Stage 5.3.5.1 added a Presentation-only draft that normalizes form strings, preserves the profile source, delegates validation to the existing Domain model and maps validation errors to form fields, plus 21 tests and CI inventory updates. It is committed at `e13a9a3` and CI-verified by run `47064694881`. It does not change Domain, Persistence, Application, AppContainer, `VehicleProfileViewModel`, OBD/ELM327 behavior or reporting.
- Stage 5.3.5.2 adds an empty-state “Добавить автомобиль” sheet backed by `VehicleProfileEditorView`; the editor keeps entered values, shows field errors from `VehicleProfileDraft`, and saves through the existing `VehicleProfileViewModel` and use case. Save guards require the empty editor state, so create-flow cannot replace an existing profile. It is ACCEPTED at commit `0d5c5a0` and CI run `47179935485`.
- Stage 5.3.5.3 adds editing of the loaded profile through the same editor sheet: `presentEditEditor()` prefills the draft, save uses the existing use case and store, preserves `source`, updates `updatedAt`, and rejects stale saves after reload. Create-flow guards remain; Domain, Persistence, Application, `AppContainer`, OBD/ELM327 and reporting are unchanged. It is ACCEPTED at commit `d6a21ad` and CI run `47272562787`.
- Stage 5.3.5.4 strengthens verification only: failed saves preserve the existing JSON, read failures surface as store errors, a restarted container reloads the saved profile, and a retry after a failed save uses the updated draft. No production source, workflow behavior, Domain, Persistence, Application, `AppContainer`, OBD/ELM327 or reporting contract changed. It is ACCEPTED at commit `2ab6ae3` and CI run `47276687817`.
- Next step: no further Stage 5.3.5.4 action is required. Do not start further work without authorization.

## Blockers and open checks
- Stage 5.3.4 and Stage 5.3.5.1 have no open CI blocker. Stage 5.3.5.1 acceptance is based on implementation commit `e13a9a3` and run `47064694881`; the docs-only follow-up has its own CI run.
- Stage 5.3.5.2 is committed and CI-verified at `0d5c5a0`; its 392/30 inventory passed in run `47179935485`.
- Stage 5.3.5.3 is committed and CI-verified at `d6a21ad`; its 403/30 inventory and 28 editor tests passed in run `47272562787`.
- Stage 5.3.5.4 is committed and CI-verified at `2ab6ae3`; its 411/30 inventory and 30 editor tests passed in run `47276687817`.
- Adapter vendor/chipset, exact firmware build beyond reported `ELM327 v1.5`, IP address and TCP port are unknown.
- User-controlled Mac/Xcode for signing and iPhone installation is unconfirmed; CI produces an unsigned IPA only.
- Parser/protocol fixtures remain synthetic; the hardware smoke test is documented, but no raw adapter/ECU capture is committed as a fixture.
- Toyota enhanced diagnostics, ABS/SRS/transmission/body-module access and Mode 04 remain unvalidated and are read-only out of scope until explicitly authorized.
- Cause of the first-session disconnect and long-duration/reconnect stability remain uncharacterized.
- Backlog: Swift 6 concurrency warnings in test fakes, AppIntents metadata warnings, Node.js 20 deprecation, final `.app/Info.plist` artifact.
- Accepted technical debt A3 (Domain-to-Core OBD type dependency) is deferred; see `PROJECT_CONTEXT.md`.

## Recent changes
- `763223e`: Stage 5.3.4 vehicle profile lifecycle accepted; CI run `47046519629` passed 354 XCTest / 28 suites with 0 failures and created the unsigned iPhone IPA.
- `e13a9a3`: Stage 5.3.5.1 vehicle profile draft accepted; CI run `47064694881` passed 375/375 XCTest across 29 suites with 0 failures and 0 skipped, `VehicleProfileDraftTests` 21/21, and created an unsigned iPhone IPA validated as a ZIP.
- Docs follow-up: Stage 5.3.5.1 acceptance record only; no source, workflow, agent or OmniRoute changes.
- `0d5c5a0`: Stage 5.3.5.2 vehicle creation accepted; CI run `47179935485` passed 392/392 XCTest across 30 suites, `VehicleProfileEditorTests` 17/17, iOS Simulator build SUCCESS, and unsigned IPA build SUCCESS.
- `d6a21ad`: Stage 5.3.5.3 vehicle profile editing accepted; CI run `47272562787` passed 403/403 XCTest across 30 suites, `VehicleProfileEditorTests` 28/28, iOS Simulator build SUCCESS, and unsigned IPA build SUCCESS.
- `2ab6ae3`: Stage 5.3.5.4 vehicle profile persistence coverage accepted; CI run `47276687817` passed 411/411 XCTest across 30 suites, `VehicleProfileEditorTests` 30/30, iOS Simulator build SUCCESS, unsigned IPA build SUCCESS, and a valid `.xcresult` bundle.
- `09d3f0f`: add vehicle profile application composition (use case, AppContainer wiring, 7 tests).
- `8a0591e`: add vehicle profile persistence (Application port, JSON store, 7 tests).
- `19ccde3`: add vehicle profile domain model and 9 validation tests.
- `f1b1ba4`: optimize project context and document hardware validation.
- `72ba8dd`: tolerate non-ASCII bytes in ATZ responses and keep raw hex in diagnostics.
- `1d82c93`: include invalid adapter bytes in diagnostics instead of discarding the response.
- `c75f4bc`, `d528812`, `8cafcab`: CI app-only scheme and unsigned iPhone IPA packaging.
- `c3b3b9f`: preserve ECU negative responses and connection-event order (Stage 5.2).
