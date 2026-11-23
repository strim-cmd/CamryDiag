# CamryDiag — OpenCode Project Instructions

Before making changes, read PROJECT_CONTEXT.md completely.

## Mission
Build CamryDiag: a personal native iPhone OBD-II diagnostic app for a 2013 Toyota Camry 2.0 using a Wi-Fi ELM327.

## Hard constraints
- Personal-use project, not a commercial product.
- Preserve the separate Omnia project and its settings; never modify Omnia here.
- Inspect the actual workspace and files before assuming paths, build setup or agent IDs.
- Distinguish confirmed facts, proposals, hypotheses and unknowns.
- Never claim compilation, tests, installation or hardware compatibility unless actually verified.
- Never invent Toyota-specific PIDs, ECU capabilities, DTC causes, adapter IPs or ports.
- Generic OBD-II does not guarantee ABS, SRS, transmission or body-module access.
- Do not clear DTCs or issue ECU write commands without explicit user confirmation and a warning about loss of diagnostic/freeze-frame/readiness information.
- Do not encourage app operation while driving.
- Prefer small, reviewable changes and tests; avoid unrelated refactors.

## Engineering expectations
- Proposed stack: Swift, SwiftUI, Apple Network framework (NWConnection), local persistence.
- Separate transport, ELM327 protocol, OBD-II commands, response framing/parsing, vehicle logic and UI.
- Serialize commands for basic ELM327 adapters.
- Handle TCP fragmentation, > prompt framing, timeouts, echo, headers, adapter errors, disconnect and reconnect.
- Query supported PID bitmaps; unsupported values must not appear as zero.
- Add parser tests using explicit captured response fixtures.
- Treat previous starter code as an unverified prototype until audited.
- Handle iOS Local Network privacy permission and validate on a real iPhone.

## Agents
The user reports 147 The Agency agents installed in .opencode/agents/ from engineering, product, project-management, testing and specialized teams. Inventory actual files/frontmatter and use only exact installed IDs. Proposed role names are not proof of installed agent IDs. Create a custom automotive specialist only after checking existing coverage.

## Workflow
1. Inspect and report workspace state.
2. Define requirements and architecture before implementation.
3. Validate automotive protocol assumptions.
4. Implement one small vertical slice at a time.
5. Test, review and report evidence.
6. Update PROJECT_CONTEXT.md when decisions change.

## First task
Read PROJECT_CONTEXT.md, inspect the repository and .opencode/agents/, then report confirmed state and prioritized next steps. Do not modify files until the inspection report is presented.
