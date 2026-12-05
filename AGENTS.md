# CamryDiag — OpenCode Project Instructions

## Start of session
- Read `DEVELOPMENT_STATE.md` first: branch, verified commit, stage, blockers, next step.
- Read `PROJECT_CONTEXT.md` only when the task needs stable architecture, OBD/ELM327 protocol or safety decisions.
- Read `docs/history/STATUS_LOG.md` only when historical evidence is explicitly requested.
- Do not re-read files already read in this session unless they changed or you need a different section.
- Prefer targeted `grep`/`glob` and exact `file:line` reads. Do not load `CODE_AUDIT.md`, `CamryDiag_Master_Development_Roadmap.md`, `opencode-debug-config.txt` or generated logs unless the task requires them.

## Mission
Build CamryDiag: a personal native iPhone OBD-II diagnostic app for a 2013 Toyota Camry XV50 1AZ-FE 2.0 L using a Wi-Fi ELM327.

## Hard constraints
- Personal-use project, not a commercial product.
- Preserve the separate Omnia project and its settings; never modify Omnia here.
- Inspect the actual workspace and files before assuming paths, build setup or agent IDs.
- Distinguish confirmed facts, proposals, hypotheses and unknowns.
- Never claim compilation, tests, installation or hardware compatibility unless actually verified.
- Never invent Toyota-specific PIDs, ECU capabilities, DTC causes, adapter IPs or ports.
- Generic OBD-II does not guarantee ABS, SRS, transmission, body-module or other non-powertrain access.
- Read-only first. Do not clear DTCs (Mode 04), run actuator tests/adaptations/coding, or issue ECU writes without explicit user authorization for that exact operation and a warning about loss of DTC/freeze-frame/readiness information.
- Do not encourage app operation while driving; test parked.
- Prefer small, reviewable changes and tests; avoid unrelated refactors.
- Do not modify `.opencode/agents/`, switch branches, rewrite Git history, commit or push unless explicitly requested.
- Do not change providers or API keys without separate permission.

## Engineering expectations
- Stack: Swift, SwiftUI, Apple Network framework (`NWConnection`), local persistence.
- Separate transport, ELM327 protocol, OBD-II commands, response framing/parsing, vehicle logic and UI.
- Serialize commands for basic ELM327 adapters.
- Handle TCP fragmentation, `>` prompt framing, timeouts, echo, headers, adapter errors, disconnect and reconnect.
- Query supported PID bitmaps; unsupported values must not appear as zero.
- Add parser tests using explicit captured or synthetic response fixtures; label their provenance.
- Treat un-audited starter code as an unverified prototype.
- Handle the iOS Local Network privacy permission and validate on a real iPhone.
- Never claim Camry/ELM327 compatibility without reproducible tests and hardware evidence.

## Agents
Only `.opencode/agents/automotive-diagnostics-engineer.md` is installed. The eight previously vendored Agency agents are excluded and preserved only in an external local backup; do not recreate them. Use exact installed IDs.

## Workflow
1. Read `DEVELOPMENT_STATE.md`; inspect only files relevant to the task.
2. Confirm requirements and architecture before implementation when needed.
3. Validate automotive protocol assumptions.
4. Implement one small vertical slice at a time.
5. Test, review and report evidence.
6. At stage close: update `DEVELOPMENT_STATE.md`; append superseded details to `docs/history/STATUS_LOG.md`; update `PROJECT_CONTEXT.md` only when a stable decision changes.

## Reporting
- Keep the final report short: changed files, checks run with results, risks/unknowns, next step.
- Do not restate project history or duplicate content already in the context files.
