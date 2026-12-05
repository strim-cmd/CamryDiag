# Diagnostic Logging

## Status

Stage 5.0 adds persistent, structured, local-only diagnostic logging. The feature and its storage-consistency/privacy remediation passed GitHub Actions run `46607281923` on commit `bcfec90c8734adcb0fa5cfc5ddf33c0c64e417dc`: simulator build passed and 319 XCTest cases across 23 suites passed. Stage 5.2 remediation passed GitHub Actions run `46627073258` on commit `c3b3b9f`. A real Wi-Fi ELM327 smoke test of generic OBD-II is recorded in `HARDWARE_VALIDATION.md`; it is not a long-duration stability test.

## Architecture

- `CamryDiag/Domain/DiagnosticLogEvent.swift` defines the versioned event schema (`schemaVersion = 1`) and ISO-8601 JSON coding helpers.
- `CamryDiag/Application/DiagnosticLogging.swift` defines the protocol-based logger, reader, filter, and export interfaces.
- `CamryDiag/Persistence/DiagnosticFileLogStore.swift` implements bounded JSONL persistence with a coordination queue for file mutations, a separate staged-write queue for slow or failing writers, atomic full-snapshot publication, and lock-linearized clear/record sequencing.
- `Core/ELM327/ELM327Client.swift` records connection lifecycle, state/generation changes, raw commands, raw responses, timeouts, adapter errors, and transport failures.
- `Application/DiagnosticsUseCase.swift` records PID discovery, live data, DTC, and freeze-frame application events, including parser success and failure.
- `Presentation/DiagnosticsViewModel.swift` records UI session generation and rejected actions.
- `Presentation/DiagnosticLogView.swift` provides filtering, event detail, refresh, clear-with-confirmation, and JSON export through the native Share Sheet.
- `AppContainer.swift` is the composition root and injects the same store as logger and reader.

## Event shape

Each JSONL record contains:

- `id`, `timestamp`, `schemaVersion`
- `category`, `severity`, `name`, `message`
- `sessionIdentifier`, `operationIdentifier`, `commandIdentifier`
- string-only `metadata`
- optional `rawRequest` and `rawResponse`
- optional structured `errorClass`

Raw protocol payloads are always placed in `rawRequest` / `rawResponse` so exported logs can be filtered or redacted later. Event construction applies one field-level sanitization and length policy to `message`, `metadata`, `rawRequest`, and `rawResponse`; identifier fields are bounded separately. The custom `DiagnosticLogEvent` decoder applies the same initialization boundary to legacy, imported, or otherwise decoded JSON so those events cannot bypass sanitization on export.

`sessionIdentifier` remains stable for one diagnostic session. `operationIdentifier` identifies one user action and is reused by the use case, session, and adapter layers; command-level work adds `commandIdentifier` without changing the session or operation identifiers.

## Storage and retention

- Directory: `Application Support/CamryDiag/DiagnosticLogs/`
- Active file: `diagnostic-events.jsonl`
- Archives: `diagnostic-events-1.jsonl` through `diagnostic-events-3.jsonl`
- Format: one JSON object per line, encoded with ISO-8601 UTC timestamps and fractional seconds.
- Rotation: starts when the active file would exceed 1 MB; up to 3 archives are retained.
- Age limit: files older than 7 days are removed.
- Record limit: reads return at most 20,000 most recent events.
- Repair: malformed, oversized, or truncated lines are skipped; valid records before and after damage are preserved and the file is rewritten only when recovery occurred.
- Failures: filesystem errors are counted internally and never crash the diagnostic flow. `clear()` and `readEvents()` throw `DiagnosticLogStorageError` directly, while non-blocking `record()` failures are reported through a bounded 256-entry typed `DiagnosticLogStorageError` queue (`nextStorageError()` / `drainStorageErrors()`), dropping the oldest value on overflow. Reported values include `.directoryUnavailable`, `.encodingFailed`, `.writeFailed`, `.recoveryFailed`, `.deletionFailed`, `.retentionFailed`, `.tombstoneCleanupFailed`, `.sequenceExhausted`, and `.publicationFailed`. A failed rewrite or publication leaves the previous snapshot intact. Age-based retention never deletes a file whose modification time cannot be read and reports metadata or removal failures as `.retentionFailed`; rotation metadata failures leave the event intact. Clear preflights injected deletion failures before mutating files, then renames the working directory to a same-filesystem tombstone and creates a fresh directory; failure before the switch preserves all old events, and an uncleaned tombstone is reported as `.tombstoneCleanupFailed` but never read as current events.

Writes are asynchronous on a dedicated staged-write queue, so logging does not block the command queue. Each event is first written with `Data.write(..., .atomic)` to a staging file and committed only after generation validation; while a clear is pending, the writer leaves eligible entries queued and `finishClear()` restarts it after the switch; if a staging write fails during or across the switch, a still-current event is requeued rather than dropped. Commit rebuilds the bounded snapshot from durable events and the staged event, then replaces the active JSONL file with `Data.write(..., .atomic)`; this avoids partial appends, at the cost of rewriting the whole bounded snapshot per published event.

The exact linearization point for `clear()` is inside the store lock: allocate the clear sequence, increment clear depth, and enqueue the directory-switch operation on the coordination queue before releasing the lock. Commits that observe a pending clear defer rather than publish; a successful switch updates `lastClearedSequence`, a failed switch does not. The switch moves the working directory to a sibling tombstone, creates a fresh directory, and restores any staging files from the tombstone into it before replaying deferred commits in ascending sequence order. If creation fails after the rename, the store attempts to rename the tombstone back and treats the clear as failed; if rollback also fails, the store restores staging files where possible, treats the clear as successful with a retained tombstone, and reports a typed cleanup error. `readEvents()` also enqueues on the coordination queue while holding the same lock, so neither a read nor a later record can overtake an already-queued clear, and a read issued during publication waits for the complete replacement snapshot rather than observing a half-written line. Events whose sequence is at or below a successful clear are discarded even if their staging write was still in flight. Tombstones are named with the working-directory identity and are removed only for that store on the next initialization; other stores' tombstones are preserved, and denial is reported as a cleanup failure.

Sequence allocation is monotonic and overflow-safe. `UInt64.max` remains a valid event sequence, but the next allocation is rejected: the event is dropped as a storage error, `currentSequenceExhausted()` becomes true, and `clear()` throws `.sequenceExhausted` rather than wrapping to zero and reordering evidence. The pending-event buffer is bounded; when the writer is slow or failing, low-severity events are dropped first and dropped/cleared/storage counters are kept internally. `warning` and `error` events are favored over `debug` and `info`. A partial JSONL tail is repaired on the next read or commit, recoverable valid records are re-encoded through the sanitizing decoder/encoder boundary, and later writes and UI operations resume normally.

## Privacy

The logger records diagnostic operations only. It does not intentionally collect passwords, tokens, Wi-Fi credentials, location, VIN, or adapter host/port; sanitization is applied at event construction to every persisted text field: identifiers, message, metadata keys and values, `rawRequest`, and `rawResponse`. The custom `DiagnosticLog` initializer sanitizes UI-facing text, and adapter-controlled identification/protocol text is sanitized in `ELM327Client`, `DiagnosticsUseCase`, and `DiagnosticsViewModel` before it reaches report or UI state; raw adapter evidence remains only in internal raw response/transcript fields and is sanitized again for report construction. `DiagnosticLogSanitizer` redacts credential assignments (`password`, `token`, `api_key`, `authorization`, `пароль`, etc.) in plain, quoted-key, escaped-delimiter, whitespace, and multiline forms; Basic and Bearer tokens including percent-encoded material; URL and scheme-less userinfo; standalone SSIDs and Wi-Fi labels; IPv4 addresses with optional leading-zero octets and ports; bracketed and unbracketed IPv6 forms including scoped, unique-local and loopback addresses; `localhost`; endpoint-bearing Unicode hostnames; dotted and single-label host:port pairs. OBD command/response payloads, version strings, and benign filenames are preserved when they are not endpoint-like. Associated error detail from `ELMError` is sanitized at the use case, client status, ViewModel and log-view boundaries; report initialization fields, command/transcript raw responses, and initialization/live-data logs are sanitized before report construction. Multiline credential assignments are redacted at the assignment itself without consuming the following line, so adjacent OBD payloads are preserved. Regex construction failures are fail-closed to a redaction marker instead of returning unsanitized input. Cases are covered by direct model tests, instrumentation tests, persistence tests, report/ViewModel tests, and export-byte tests, but sanitization is heuristic and is not a guarantee; exported logs must still be reviewed before sharing outside the device.

## Export

The log screen exports the filtered event list as a JSON document with app version, build number, export time, coverage timestamps, event count, and a redaction notice stating that heuristic sanitization is not a guarantee. Because all exported events are `DiagnosticLogEvent` values created through the sanitizing initializer or decoder, export does not re-sanitize already-clean evidence; export bytes are tested to confirm that secrets and endpoints do not survive serialization. Export uses `UIActivityViewController` on iOS.

## Known limitations

- Logging is local-only; there is no cloud sync or remote upload.
- Rotation and record-limit pruning are best-effort by whole files, not byte-exact.
- Atomic publication rewrites the whole bounded snapshot rather than appending only the new line. This is deliberate for consistency but increases write amplification as the log approaches its file/record limits.
- Staged writes prevent stale bytes after clear and protect readers from slow writers, but a process termination between staging and commit leaves that event uncommitted; stale staging files are removed on the next store initialization. A failed publication preserves the previous snapshot and drops only the staged event being published. A tombstone whose physical cleanup fails is kept outside the working directory, reported through the typed error queue, and retried on the next initialization.
- Sanitizer regex coverage is heuristic. The XCTest coverage passed in GitHub Actions; this Windows workspace cannot run native XCTest, and new Unicode-property or lookbehind patterns must be exercised by CI.
- The UIKit Share Sheet is exercised through export data tests only; no UI automation or real-device share test has been run.
- Hardware evidence is limited to the generic OBD-II smoke test in `HARDWARE_VALIDATION.md`; long-duration stability, reconnect behavior and non-powertrain modules remain unvalidated.
- Native `xcodebuild` is unavailable in this Windows workspace; verified build and test results come from GitHub Actions. Future code changes still need their own CI run.
- Existing A3 Domain-to-Core coupling remains unchanged. `Scripts/check_dependency_direction.py` enforces import-direction limits for the single-target layout and includes a synthetic forbidden-import self-test; it does not resolve type-level coupling through shared compilation.
- The `DiagnosticsViewModel` connection-state ordering race was remediated in Stage 5.2 (`c3b3b9f`, CI run `46627073258`).
