# CamryDiag — Development State

Last updated: 2026-12-02. Current state only; history lives in `docs/history/STATUS_LOG.md`.

## Branch and verified commit
- Branch: `opencode/setup` (no branch switch performed).
- `HEAD`: `8a0591e81b8630b1c00a3eb073bd0ac8dfffa02e`, equal to `origin/opencode/setup`.
- `HEAD` verified by GitHub Actions PR run `46887833553` (2026-12-02): success; `Executed 335 tests, with 0 failures`, `Verified 335 executed XCTest cases across 25 suites`, and `Created unsigned iPhone IPA`.
- Push run `46887822472` and its rerun attempt 2 failed before tests because no hosted macOS runner was acquired; this is CI infrastructure failure, not a code or test failure.
- Stage 5.3.1 domain model is committed at `19ccde36803919f6c435315299891993e3f7445a`; Stage 5.3.2 persistence is committed at `8a0591e81b8630b1c00a3eb073bd0ac8dfffa02e`.
- The working tree was clean and synced with `origin/opencode/setup` after the Stage 5.3.2 push.

## Stage 5.3 — Vehicle profile
- Stage 5.3.1 added `VehicleProfile` with validation for required fields, VIN, model year and displacement, plus `VehicleProfileModelTests` (9 tests).
- Stage 5.3.2 added the Application `VehicleProfileStoring` port and `JSONVehicleProfileStore` with versioned JSON, atomic writes and explicit storage errors, plus `VehicleProfileStoreTests` (7 tests).
- Stage 5.3.2 is committed and CI-verified: 335 XCTest cases across 25 suites, 0 failures.
- Stage 5.3.3 Application Composition is implemented in the working tree; it is not committed and has not been CI-verified.

## Real connection to Camry
- Real hardware smoke test completed on a Wi-Fi ELM327 reporting `ELM327 v1.5`; adapter-reported protocol `ISO 15765-4 (CAN 11/500)`. Details and caveats: `HARDWARE_VALIDATION.md`.
- Initialization succeeded. The second session read 39 supported PIDs across four ranges: `010C` 1357 → 1425.75 RPM, `0105` 16 °C, `010D` 0 km/h.
- Mode 03 returned `4300` (no stored generic DTC); Mode 07 returned `4700` (no pending generic DTC); Mode 0A returned `NO DATA`, so permanent-DTC absence is not confirmed.
- The first session was closed by the adapter after about two minutes; the second completed initialization, PID discovery, live data and DTC reads. A stray `FC` byte appeared in ATZ, but identification and initialization still succeeded.
- This is a generic OBD-II smoke test, not proof of long-duration stability. ABS, SRS, TCM, body modules and Toyota Enhanced Diagnostics were not validated. Vehicle identity remains user-confirmed; the log does not identify the ECU or confirm 1AZ-FE.
- Adapter IP/port and hardware details beyond reported `ELM327 v1.5` were not recorded.

## Current stage and next step
- Current stage: Stage 5.3.3 Application Composition is implemented in the working tree; commit and CI verification are pending.
- Scope completed locally: added `VehicleProfileUseCase`, wired `JSONVehicleProfileStore` through `AppContainer` with injectable `logStore` and `vehicleProfileStore`, and added 7 tests; UI, OBD behavior and diagnostics logic are unchanged.
- Next step: review the diff, commit when approved, and verify on GitHub Actions with expected `342` XCTest / `27` suites.

## Blockers and open checks
- Push CI verification for `8a0591e` is blocked by GitHub hosted macOS runner assignment failures; PR run `46887833553` succeeded for the same commit.
- Adapter vendor/chipset, exact firmware build beyond reported `ELM327 v1.5`, IP address and TCP port are unknown.
- User-controlled Mac/Xcode for signing and iPhone installation is unconfirmed; CI produces an unsigned IPA only.
- Parser/protocol fixtures remain synthetic; the hardware smoke test is documented, but no raw adapter/ECU capture is committed as a fixture.
- Toyota enhanced diagnostics, ABS/SRS/transmission/body-module access and Mode 04 remain unvalidated and are read-only out of scope until explicitly authorized.
- Cause of the first-session disconnect and long-duration/reconnect stability remain uncharacterized.
- Backlog: Swift 6 concurrency warnings in test fakes, AppIntents metadata warnings, Node.js 20 deprecation, final `.app/Info.plist` artifact.
- Accepted technical debt A3 (Domain-to-Core OBD type dependency) is deferred; see `PROJECT_CONTEXT.md`.

## Recent changes
- `8a0591e`: add vehicle profile persistence (Application port, JSON store, 7 tests).
- `19ccde3`: add vehicle profile domain model and 9 validation tests.
- `f1b1ba4`: optimize project context and document hardware validation.
- `72ba8dd`: tolerate non-ASCII bytes in ATZ responses and keep raw hex in diagnostics.
- `1d82c93`: include invalid adapter bytes in diagnostics instead of discarding the response.
- `c75f4bc`, `d528812`, `8cafcab`: CI app-only scheme and unsigned iPhone IPA packaging.
- `c3b3b9f`: preserve ECU negative responses and connection-event order (Stage 5.2).
