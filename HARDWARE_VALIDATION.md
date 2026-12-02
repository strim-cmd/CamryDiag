# CamryDiag — Hardware Validation

Recorded: 2026-12-02. Current hardware smoke-test record; history lives in
`docs/history/STATUS_LOG.md`.

## Purpose and scope

Document a controlled, read-only smoke test of CamryDiag against a real Wi-Fi
ELM327 adapter and generic OBD-II on the vehicle. This is evidence of basic
connectivity and generic diagnostic reads, not a long-duration operational
stability or compatibility certification.

## Environment

- Repository baseline: branch `opencode/setup`, `HEAD` `72ba8dd`; Stage 5.0 CI
  run `46607281923`, Stage 5.2 CI run `46627073258`. The exact app build used
  for the hardware sessions is not specified in the supplied log facts.
- Client: CamryDiag diagnostic client; device model and iOS version are not
  specified in the supplied log facts.
- Adapter: real Wi-Fi ELM327 over TCP, reporting `ELM327 v1.5`.
- Adapter protocol: `ISO 15765-4 (CAN 11/500)`.
- Vehicle identity: Toyota Camry XV50, model year 2013, 1AZ-FE 2.0 L
  (user-confirmed). This was not derived from the diagnostic log.
- Adapter IP address, TCP port, hardware vendor, chipset and genuine/clone
  status were not recorded.
- Conditions: read-only generic OBD-II; `010D` reported 0 km/h; no Mode 04 or
  ECU writes.

## Verified scenario

1. A real TCP connection to the Wi-Fi ELM327 was established.
2. ELM327 initialization completed and the adapter identified itself as
   `ELM327 v1.5`; the adapter reported `ISO 15765-4 (CAN 11/500)`.
3. A vehicle ECU responded to the generic supported-PID request `0100`.
4. In the second session, supported-PID discovery found 39 PIDs across four
   bitmap ranges.
5. Live data was read for `010C`, `0105` and `010D`.
6. Mode 03, Mode 07 and Mode 0A requests were sent.
7. The first session ended when the adapter closed the connection after about
   two minutes. The second session completed initialization, PID discovery,
   live-data reads and DTC reads.

## Confirmed results

| Check | Result |
|---|---|
| Real TCP connection to ELM327 | Confirmed |
| Adapter identification | `ELM327 v1.5` |
| Adapter-reported protocol | `ISO 15765-4 (CAN 11/500)` |
| ELM327 initialization | Successful |
| ECU response to `0100` | Received |
| Supported PIDs | 39 across four ranges |
| `010C` engine RPM | 1357 RPM, later 1425.75 RPM |
| `0105` coolant temperature | 16 °C |
| `010D` vehicle speed | 0 km/h |
| Mode 03 stored generic DTCs | `4300`; none reported |
| Mode 07 pending generic DTCs | `4700`; none reported |
| Mode 0A permanent generic DTCs | `NO DATA` |

The log confirms successful generic OBD-II reads. The numeric values are
samples from the sessions, not calibration or sensor-accuracy evidence.

Mode 0A returned `NO DATA`. This does **not** confirm the absence of permanent
DTCs; it only records that no permanent-DTC data was returned.

## Session stability and adapter noise

- The first session was closed by the adapter after approximately two minutes.
  The cause was not established.
- The second session completed initialization, supported-PID discovery,
  live-data reads and DTC reads successfully.
- ATZ contained a stray byte `FC`. Adapter identification and subsequent
  initialization still succeeded. The frequency and effect of this noise were
  not characterized.
- These results support basic smoke-test operation only; they are not evidence
  of long-duration stability, reconnect reliability or production readiness.

## Limitations

- Only generic OBD-II powertrain data was exercised. ABS, SRS, TCM,
  transmission, body modules and other non-powertrain ECUs were **not**
  validated.
- Toyota Enhanced Diagnostics was **not** validated.
- No Mode 04 clear/reset, actuator test, adaptation, coding or ECU write was
  performed.
- The log does not identify the ECU, VIN or calibration. No ECU identity or
  engine-code confirmation is inferred from it.
- No long-duration driving or repeated reconnect test was performed.
- This document does not add the raw log as a test fixture.

## Unknowns

- Adapter IP address and TCP port.
- Adapter vendor, chipset, exact firmware build beyond reported `ELM327 v1.5`,
  and genuine/clone status.
- Cause of the first-session disconnect and behavior under long sessions.
- Permanent-DTC status, because Mode 0A returned `NO DATA`.
- ABS, SRS, TCM, body-module and Toyota Enhanced Diagnostics access.
- VIN, ECU calibration/variant and any log-derived confirmation of 1AZ-FE.

## Evidence provenance

This record is based on diagnostic-log facts supplied by the project owner on
2026-12-02. The raw log and endpoint details are not included here. No values or
hardware characteristics beyond the supplied facts have been added.
