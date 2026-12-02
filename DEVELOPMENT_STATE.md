# CamryDiag — Development State

Last updated: 2026-12-02. Current state only; history lives in `docs/history/STATUS_LOG.md`.

## Branch and verified commit
- Branch: `opencode/setup` (no branch switch performed).
- `HEAD`: `72ba8ddee3ee7c147427cb0b9e622cc7c58591d4`, equal to `origin/opencode/setup`.
- `HEAD` verified by GitHub Actions run `46673302160` (2026-12-01): success; log contains `Verified 319 executed XCTest cases across 23 suites` and `Created unsigned iPhone IPA`.
- Earlier Stage 5.0 verification: run `46607281923`, commit `bcfec90c8734adcb0fa5cfc5ddf33c0c64e417dc`, 319 XCTest cases across 23 suites.
- Stage A and hardware-validation documentation changes are documentation-only and uncommitted; no Swift, XCTest, workflow or build configuration changes.

## Stage 5.0
Closed. Simulator build passed and 319 XCTest cases across 23 suites passed. It added versioned structured events, a protocol-based logger, JSONL local persistence with rotation/retention/repair, instrumentation across ELM327/use case/ViewModel, a log viewer with filtering/detail/refresh/clear confirmation, JSON Share Sheet export and four XCTest suites. Details: `CamryDiag/Documentation/DiagnosticLogging.md`.

## Real connection to Camry
- Real hardware smoke test completed on a Wi-Fi ELM327 reporting `ELM327 v1.5`; adapter-reported protocol `ISO 15765-4 (CAN 11/500)`. Details and caveats: `HARDWARE_VALIDATION.md`.
- Initialization succeeded. The second session read 39 supported PIDs across four ranges: `010C` 1357 → 1425.75 RPM, `0105` 16 °C, `010D` 0 km/h.
- Mode 03 returned `4300` (no stored generic DTC); Mode 07 returned `4700` (no pending generic DTC); Mode 0A returned `NO DATA`, so permanent-DTC absence is not confirmed.
- The first session was closed by the adapter after about two minutes; the second completed initialization, PID discovery, live data and DTC reads. A stray `FC` byte appeared in ATZ, but identification and initialization still succeeded.
- This is a generic OBD-II smoke test, not proof of long-duration stability. ABS, SRS, TCM, body modules and Toyota Enhanced Diagnostics were not validated. Vehicle identity remains user-confirmed; the log does not identify the ECU or confirm 1AZ-FE.
- Adapter IP/port and hardware details beyond reported `ELM327 v1.5` were not recorded.

## Current stage and next step
- Current stage: Stage 5.2 remediation is committed (`c3b3b9f`, CI run `46627073258` success). A controlled, read-only hardware smoke test of generic OBD-II has been completed; see `HARDWARE_VALIDATION.md`.
- Next step: review the smoke-test evidence and scope any further work separately; repeat controlled sessions if connection stability or reconnect behavior needs characterization. Do not extend to non-generic modules without explicit authorization.

## Blockers and open checks
- Adapter vendor/chipset, exact firmware build beyond reported `ELM327 v1.5`, IP address and TCP port are unknown.
- User-controlled Mac/Xcode for signing and iPhone installation is unconfirmed; CI produces an unsigned IPA only.
- Parser/protocol fixtures remain synthetic; the hardware smoke test is documented, but no raw adapter/ECU capture is committed as a fixture.
- Toyota enhanced diagnostics, ABS/SRS/transmission/body-module access and Mode 04 remain unvalidated and are read-only out of scope until explicitly authorized.
- Cause of the first-session disconnect and long-duration/reconnect stability remain uncharacterized.
- Backlog: Swift 6 concurrency warnings in test fakes, AppIntents metadata warnings, Node.js 20 deprecation, final `.app/Info.plist` artifact.
- Accepted technical debt A3 (Domain-to-Core OBD type dependency) is deferred; see `PROJECT_CONTEXT.md`.

## Recent changes
- Documented the real generic OBD-II hardware smoke test in `HARDWARE_VALIDATION.md`; corrected README and logging status references.
- `72ba8dd`: tolerate non-ASCII bytes in ATZ responses and keep raw hex in diagnostics.
- `1d82c93`: include invalid adapter bytes in diagnostics instead of discarding the response.
- `c75f4bc`, `d528812`, `8cafcab`: CI app-only scheme and unsigned iPhone IPA packaging.
- `c3b3b9f`: preserve ECU negative responses and connection-event order (Stage 5.2).
