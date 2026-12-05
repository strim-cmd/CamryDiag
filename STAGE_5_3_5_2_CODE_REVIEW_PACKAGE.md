# CamryDiag — Stage 5.3.5.2 Code Review Package

Generated: 2026-12-03T21:57:50

Read-only review package for the current uncommitted Stage 5.3.5.2 Review Fixes state.

The Git status snapshots in this package were captured before this package file was regenerated. The package file itself is a requested untracked review artifact.

No secret files, token values, passwords, credential stores or environment files are included. The workflow contains GitHub Actions variable references, not secret values.

## 1. Git preflight

- Branch: `opencode/setup` (expected `opencode/setup`)
- HEAD: `5217581b19a4ea21f4244d62c566e74e416a8038` (expected `5217581b19a4ea21f4244d62c566e74e416a8038`)
- Upstream: `origin/opencode/setup` (expected `origin/opencode/setup`)
- Ahead/behind: `0/0` (expected `0/0`)
- Preflight result: `PASS`

### 1.1 `git status --short`

```
 M .github/workflows/ios-build-test.yml
 M CamryDiag/Presentation/ContentView.swift
 M CamryDiag/Presentation/VehicleProfileDraft.swift
 M CamryDiag/Presentation/VehicleProfileViewModel.swift
 M DEVELOPMENT_STATE.md
 M PROJECT_CONTEXT.md
 M docs/history/STATUS_LOG.md
?? CamryDiag/Presentation/VehicleProfileEditorView.swift
?? CamryDiagTests/VehicleProfileEditorTests.swift
?? STAGE_5_3_5_2_CODE_REVIEW_PACKAGE.md
```

**Exit code:** `0`

### 1.2 `git status`

```
On branch opencode/setup
Your branch is up to date with 'origin/opencode/setup'.

Changes not staged for commit:
  (use "git add <file>..." to update what will be committed)
  (use "git restore <file>..." to discard changes in working directory)
	modified:   .github/workflows/ios-build-test.yml
	modified:   CamryDiag/Presentation/ContentView.swift
	modified:   CamryDiag/Presentation/VehicleProfileDraft.swift
	modified:   CamryDiag/Presentation/VehicleProfileViewModel.swift
	modified:   DEVELOPMENT_STATE.md
	modified:   PROJECT_CONTEXT.md
	modified:   docs/history/STATUS_LOG.md

Untracked files:
  (use "git add <file>..." to include in what will be committed)
	CamryDiag/Presentation/VehicleProfileEditorView.swift
	CamryDiagTests/VehicleProfileEditorTests.swift
	STAGE_5_3_5_2_CODE_REVIEW_PACKAGE.md

no changes added to commit (use "git add" and/or "git commit -a")
```

**Exit code:** `0`

### 1.3 Branch/HEAD/upstream/ahead-behind

```
branch: opencode/setup
HEAD: 5217581b19a4ea21f4244d62c566e74e416a8038
upstream: origin/opencode/setup
ahead/behind: 0/0
```

## 2. Full diff relative to HEAD and new files

### 2.1 Tracked modified files — `git diff HEAD -- <file>`

### .github/workflows/ios-build-test.yml

```diff
diff --git a/.github/workflows/ios-build-test.yml b/.github/workflows/ios-build-test.yml
index 43279f8..7bec9b0 100644
--- a/.github/workflows/ios-build-test.yml
+++ b/.github/workflows/ios-build-test.yml
@@ -27,9 +27,9 @@ env:
   XCODEGEN_VERSION: 2.49.0
   XCODEGEN_SHA256: ae5598b33a19ad1e23e775d6648f97375c3529c970905f489358a21055b65e53
   CI_BUNDLE_IDENTIFIER: ${{ vars.CAMRYDIAG_BUNDLE_IDENTIFIER }}
-  REQUIRED_XCTEST_SUITES: OBDParserFixtureTests,ELMProtocolTests,ELM327ClientQueueTests,ELMEndpointValidatorTests,DiagnosticsUseCaseTests,DiagnosticsViewModelTests,DomainStateTests,DiagnosticReportBuilderTests,DiagnosticReportFormatterTests,ELMInitializationTests,PIDBitmapParserTests,PIDDiscoveryTests,OBDLiveDataDecoderTests,PIDAvailabilityTests,PIDMetadataTests,DTCParserTests,DTCServiceTests,FreezeFrameParserTests,FreezeFrameServiceTests,DiagnosticLogModelTests,DiagnosticLogStoreTests,DiagnosticLogExportTests,DiagnosticLoggingInstrumentationTests,VehicleProfileModelTests,VehicleProfileStoreTests,VehicleProfileUseCaseTests,AppContainerTests,VehicleProfileViewModelTests,VehicleProfileDraftTests
-  EXPECTED_XCTEST_COUNT: 375
-  EXPECTED_XCTEST_SUITE_COUNTS: '{"OBDParserFixtureTests":7,"ELMProtocolTests":3,"ELM327ClientQueueTests":6,"ELMEndpointValidatorTests":3,"DiagnosticsUseCaseTests":11,"DiagnosticsViewModelTests":12,"DomainStateTests":4,"DiagnosticReportBuilderTests":32,"DiagnosticReportFormatterTests":9,"ELMInitializationTests":18,"PIDBitmapParserTests":11,"PIDDiscoveryTests":8,"OBDLiveDataDecoderTests":17,"PIDAvailabilityTests":10,"PIDMetadataTests":6,"DTCParserTests":22,"DTCServiceTests":14,"FreezeFrameParserTests":25,"FreezeFrameServiceTests":19,"DiagnosticLogModelTests":19,"DiagnosticLogStoreTests":41,"DiagnosticLogExportTests":9,"DiagnosticLoggingInstrumentationTests":13,"VehicleProfileModelTests":9,"VehicleProfileStoreTests":7,"VehicleProfileUseCaseTests":5,"AppContainerTests":3,"VehicleProfileViewModelTests":11,"VehicleProfileDraftTests":21}'
+  REQUIRED_XCTEST_SUITES: OBDParserFixtureTests,ELMProtocolTests,ELM327ClientQueueTests,ELMEndpointValidatorTests,DiagnosticsUseCaseTests,DiagnosticsViewModelTests,DomainStateTests,DiagnosticReportBuilderTests,DiagnosticReportFormatterTests,ELMInitializationTests,PIDBitmapParserTests,PIDDiscoveryTests,OBDLiveDataDecoderTests,PIDAvailabilityTests,PIDMetadataTests,DTCParserTests,DTCServiceTests,FreezeFrameParserTests,FreezeFrameServiceTests,DiagnosticLogModelTests,DiagnosticLogStoreTests,DiagnosticLogExportTests,DiagnosticLoggingInstrumentationTests,VehicleProfileModelTests,VehicleProfileStoreTests,VehicleProfileUseCaseTests,AppContainerTests,VehicleProfileViewModelTests,VehicleProfileDraftTests,VehicleProfileEditorTests
+  EXPECTED_XCTEST_COUNT: 392
+  EXPECTED_XCTEST_SUITE_COUNTS: '{"OBDParserFixtureTests":7,"ELMProtocolTests":3,"ELM327ClientQueueTests":6,"ELMEndpointValidatorTests":3,"DiagnosticsUseCaseTests":11,"DiagnosticsViewModelTests":12,"DomainStateTests":4,"DiagnosticReportBuilderTests":32,"DiagnosticReportFormatterTests":9,"ELMInitializationTests":18,"PIDBitmapParserTests":11,"PIDDiscoveryTests":8,"OBDLiveDataDecoderTests":17,"PIDAvailabilityTests":10,"PIDMetadataTests":6,"DTCParserTests":22,"DTCServiceTests":14,"FreezeFrameParserTests":25,"FreezeFrameServiceTests":19,"DiagnosticLogModelTests":19,"DiagnosticLogStoreTests":41,"DiagnosticLogExportTests":9,"DiagnosticLoggingInstrumentationTests":13,"VehicleProfileModelTests":9,"VehicleProfileStoreTests":7,"VehicleProfileUseCaseTests":5,"AppContainerTests":3,"VehicleProfileViewModelTests":11,"VehicleProfileDraftTests":21,"VehicleProfileEditorTests":17}'

 jobs:
   build-and-test:
```

**stderr:**

```
warning: in the working copy of '.github/workflows/ios-build-test.yml', LF will be replaced by CRLF the next time Git touches it
```

**Exit code:** `0`

### CamryDiag/Presentation/ContentView.swift

```diff
diff --git a/CamryDiag/Presentation/ContentView.swift b/CamryDiag/Presentation/ContentView.swift
index c4bd849..1f9a0ad 100644
--- a/CamryDiag/Presentation/ContentView.swift
+++ b/CamryDiag/Presentation/ContentView.swift
@@ -27,6 +27,9 @@ struct ContentView: View {
             .background(Color(uiColor: .systemGroupedBackground))
             .navigationTitle("CamryDiag")
             .onAppear { profileViewModel.loadIfNeeded() }
+            .sheet(isPresented: $profileViewModel.isEditorPresented) {
+                VehicleProfileEditorView(profileViewModel: profileViewModel)
+            }
         }
     }

@@ -46,6 +49,10 @@ struct ContentView: View {
                 Text("Профиль автомобиля ещё не настроен.")
                     .font(.subheadline)
                     .foregroundStyle(.secondary)
+                Button("Добавить автомобиль") {
+                    profileViewModel.presentCreateEditor()
+                }
+                .buttonStyle(.borderedProminent)
             case .loaded(let profile):
                 Text(profile.displayName).font(.headline)
                 Text("\(profile.modelYear) • \(String(format: "%.1f", profile.displacementLiters)) л • \(profile.engineCode)")
```

**stderr:**

```
warning: in the working copy of 'CamryDiag/Presentation/ContentView.swift', LF will be replaced by CRLF the next time Git touches it
```

**Exit code:** `0`

### CamryDiag/Presentation/VehicleProfileDraft.swift

```diff
diff --git a/CamryDiag/Presentation/VehicleProfileDraft.swift b/CamryDiag/Presentation/VehicleProfileDraft.swift
index 80930c1..9d1faa5 100644
--- a/CamryDiag/Presentation/VehicleProfileDraft.swift
+++ b/CamryDiag/Presentation/VehicleProfileDraft.swift
@@ -1,6 +1,6 @@
 import Foundation

-enum VehicleProfileDraftField: String, CaseIterable, Equatable, Sendable {
+enum VehicleProfileDraftField: String, CaseIterable, Hashable, Sendable {
     case displayName
     case make
     case model
```

**stderr:**

```
warning: in the working copy of 'CamryDiag/Presentation/VehicleProfileDraft.swift', LF will be replaced by CRLF the next time Git touches it
```

**Exit code:** `0`

### CamryDiag/Presentation/VehicleProfileViewModel.swift

```diff
diff --git a/CamryDiag/Presentation/VehicleProfileViewModel.swift b/CamryDiag/Presentation/VehicleProfileViewModel.swift
index 9029612..4d3ace6 100644
--- a/CamryDiag/Presentation/VehicleProfileViewModel.swift
+++ b/CamryDiag/Presentation/VehicleProfileViewModel.swift
@@ -12,12 +12,68 @@ enum VehicleProfileState: Equatable, Sendable {
 final class VehicleProfileViewModel: ObservableObject {
     @Published private(set) var state: VehicleProfileState = .loading
     @Published private(set) var saveError: String?
+    @Published private(set) var editorFieldErrors: [VehicleProfileDraftField: String] = [:]
+    @Published var isEditorPresented = false
+    @Published var editorDraft = VehicleProfileDraft()

     private let useCase: VehicleProfileUseCaseProtocol
+    private let now: () -> Date
     private var loadAttempted = false

-    init(useCase: VehicleProfileUseCaseProtocol) {
+    init(
+        useCase: VehicleProfileUseCaseProtocol,
+        now: @escaping () -> Date = { Date() }
+    ) {
         self.useCase = useCase
+        self.now = now
+    }
+
+    func presentCreateEditor() {
+        guard case .empty = state else { return }
+        editorDraft = VehicleProfileDraft()
+        editorFieldErrors = [:]
+        saveError = nil
+        isEditorPresented = true
+    }
+
+    func dismissEditor() {
+        isEditorPresented = false
+        editorFieldErrors = [:]
+        saveError = nil
+    }
+
+    @discardableResult
+    func saveEditorDraft() -> Bool {
+        guard case .empty = state else { return false }
+        guard isEditorPresented else { return false }
+
+        editorFieldErrors = [:]
+        saveError = nil
+
+        let profile: VehicleProfile
+        do {
+            profile = try editorDraft.makeProfile(updatedAt: now())
+        } catch let error as VehicleProfileDraftError {
+            editorFieldErrors[error.field] = error.errorDescription
+                ?? "Проверьте значение поля."
+            return false
+        } catch {
+            saveError = saveErrorMessage(for: error)
+            return false
+        }
+
+        save(profile)
+        guard saveError == nil else { return false }
+        isEditorPresented = false
+        return true
+    }
+
+    func editorError(for field: VehicleProfileDraftField) -> String? {
+        editorFieldErrors[field]
+    }
+
+    func clearEditorError(for field: VehicleProfileDraftField) {
+        editorFieldErrors[field] = nil
     }

     func loadIfNeeded() {
```

**stderr:**

```
warning: in the working copy of 'CamryDiag/Presentation/VehicleProfileViewModel.swift', LF will be replaced by CRLF the next time Git touches it
```

**Exit code:** `0`

### DEVELOPMENT_STATE.md

```diff
diff --git a/DEVELOPMENT_STATE.md b/DEVELOPMENT_STATE.md
index e84f2ae..ac8463d 100644
--- a/DEVELOPMENT_STATE.md
+++ b/DEVELOPMENT_STATE.md
@@ -4,10 +4,11 @@ Last updated: 2026-12-03. Current state only; history lives in `docs/history/STA

 ## Branch and verified commit
 - Branch: `opencode/setup` (no branch switch performed).
-- `HEAD`: docs-only Stage 5.3.5.1 acceptance follow-up on top of implementation commit `e13a9a3ed4000fe312b60a64832dc3c8de63e476`, equal to `origin/opencode/setup`.
+- `HEAD`: `5217581b19a4ea21f4244d62c566e74e416a8038` (docs-only Stage 5.3.5.1 acceptance follow-up on top of implementation commit `e13a9a3ed4000fe312b60a64832dc3c8de63e476`), equal to `origin/opencode/setup`.
 - Implementation commit `e13a9a3ed4000fe312b60a64832dc3c8de63e476` verified by GitHub Actions run `47064694881` (2026-12-03): success; 375/375 XCTest across 29 suites, 0 failures, 0 skipped, `VehicleProfileDraftTests` 21/21, iOS build SUCCESS, and an unsigned iPhone IPA validated as a ZIP.
 - Stage 5.3.1 domain model is committed at `19ccde36803919f6c435315299891993e3f7445a`; Stage 5.3.2 persistence is committed at `8a0591e81b8630b1c00a3eb073bd0ac8dfffa02e`; Stage 5.3.3 composition is committed at `09d3f0f962b8cb68110368575d4ebfa48325d119`; Stage 5.3.4 lifecycle is committed at `763223ea59a3c25389e7961607d9b43ac2a0e956`; Stage 5.3.5.1 draft is committed at `e13a9a3ed4000fe312b60a64832dc3c8de63e476`.
 - The working tree was clean and synced with `origin/opencode/setup` before the docs-only acceptance follow-up. The Stage 5.3.5.0 documentation baseline and Stage 5.3.5.1 draft, tests and CI inventory are committed in `e13a9a3`; the follow-up changes only documentation and is not part of the implementation commit.
+- The current working tree contains uncommitted Stage 5.3.5.2 implementation, tests, CI inventory updates and documentation updates; `HEAD` remains `5217581b19a4ea21f4244d62c566e74e416a8038`. These changes are not published on remote and have no CI run.

 ## Stage 5.3 — Vehicle profile
 - Stage 5.3.1 added `VehicleProfile` with validation for required fields, VIN, model year and displacement, plus `VehicleProfileModelTests` (9 tests).
@@ -16,6 +17,7 @@ Last updated: 2026-12-03. Current state only; history lives in `docs/history/STA
 - Stage 5.3.3 added `VehicleProfileUseCase` and wired the profile store through `AppContainer` with 7 tests; committed at `09d3f0f` and CI-verified at 342 XCTest / 27 suites.
 - Stage 5.3.4 Vehicle Profile Lifecycle is ACCEPTED at commit `763223ea59a3c25389e7961607d9b43ac2a0e956`: it adds `VehicleProfileViewModel`, the dynamic profile card, `VehicleProfileViewModelTests` (11 tests) and `AppContainerTests` (3 tests). GitHub Actions run `47046519629` passed 354 XCTest across 28 suites with 0 failures, iOS build SUCCESS, and an unsigned iPhone IPA.
 - Stage 5.3.5.1 Vehicle Profile Draft is ACCEPTED at implementation commit `e13a9a3ed4000fe312b60a64832dc3c8de63e476`: it adds `VehicleProfileDraft`, `VehicleProfileDraftTests` (21 tests) and an updated CI inventory (375 XCTest cases across 29 suites). GitHub Actions run `47064694881` passed 375/375 XCTest with 0 failures and 0 skipped, iOS build SUCCESS, and an unsigned iPhone IPA validated as a ZIP. The IPA is not signed and is not ready for installation; the docs-only acceptance follow-up is separate from the implementation commit.
+- Stage 5.3.5.2 Vehicle creation from empty state is IMPLEMENTED in the working tree, with FINAL REVIEW PASS WITH NOTES, PENDING CI. It is not accepted, not committed, not published on remote and not CI-verified. It adds `VehicleProfileEditorView`, an empty-state "Добавить автомобиль" sheet, draft/field error/save handling in `VehicleProfileViewModel`, and `VehicleProfileEditorTests` (17 tests). Save guards prevent create-flow writes outside the empty editor state, so an existing profile is not overwritten through the create flow. The current CI inventory expects 392 XCTest cases across 30 suites.

 ## Real connection to Camry
 - Real hardware smoke test completed on a Wi-Fi ELM327 reporting `ELM327 v1.5`; adapter-reported protocol `ISO 15765-4 (CAN 11/500)`. Details and caveats: `HARDWARE_VALIDATION.md`.
@@ -26,13 +28,15 @@ Last updated: 2026-12-03. Current state only; history lives in `docs/history/STA
 - Adapter IP/port and hardware details beyond reported `ELM327 v1.5` were not recorded.

 ## Current stage and next step
-- Current stage: Stage 5.3.5.1 Vehicle Profile Draft is ACCEPTED; Stage 5.3.5.2 has not started.
+- Current stage: Stage 5.3.5.1 Vehicle Profile Draft is ACCEPTED; Stage 5.3.5.2 Vehicle creation from empty state is IMPLEMENTED, FINAL REVIEW PASS WITH NOTES, PENDING CI, and is not accepted or CI-verified.
 - Stage 5.3.4 delivered `VehicleProfileViewModel` with `loading`/`empty`/`loaded`/`failed`, one-time loading, reload and save handling; it is wired through `AppContainer` and `ContentView`, with 11 lifecycle tests and one `AppContainer` injection test. OBD/ELM327 behavior, Domain, Persistence and reporting are unchanged.
 - Stage 5.3.5.1 added a Presentation-only draft that normalizes form strings, preserves the profile source, delegates validation to the existing Domain model and maps validation errors to form fields, plus 21 tests and CI inventory updates. It is committed at `e13a9a3` and CI-verified by run `47064694881`. It does not change Domain, Persistence, Application, AppContainer, `VehicleProfileViewModel`, OBD/ELM327 behavior or reporting.
-- Next step: await explicit instruction for Stage 5.3.5.2. The docs-only acceptance follow-up commit is separate from the Stage 5.3.5.1 implementation commit.
+- Stage 5.3.5.2 adds an empty-state “Добавить автомобиль” sheet backed by `VehicleProfileEditorView`; the editor keeps entered values, shows field errors from `VehicleProfileDraft`, and saves through the existing `VehicleProfileViewModel` and use case. Save guards require the empty editor state, so create-flow cannot replace an existing profile. Final review is PASS WITH NOTES; the slice is uncommitted, unpublished and has no CI evidence.
+- Next step: publish the uncommitted Stage 5.3.5.2 slice and verify CI only after explicit authorization. CI was not run for this slice because the changes are not on remote. Do not start Stage 5.3.5.3.

 ## Blockers and open checks
 - Stage 5.3.4 and Stage 5.3.5.1 have no open CI blocker. Stage 5.3.5.1 acceptance is based on implementation commit `e13a9a3` and run `47064694881`; the docs-only follow-up has its own CI run.
+- Stage 5.3.5.2 is uncommitted and unpublished; CI was not run for its 392/30 inventory, so compilation and XCTest remain unconfirmed. The local Windows workspace has no Swift/Xcode toolchain.
 - Adapter vendor/chipset, exact firmware build beyond reported `ELM327 v1.5`, IP address and TCP port are unknown.
 - User-controlled Mac/Xcode for signing and iPhone installation is unconfirmed; CI produces an unsigned IPA only.
 - Parser/protocol fixtures remain synthetic; the hardware smoke test is documented, but no raw adapter/ECU capture is committed as a fixture.
@@ -45,6 +49,7 @@ Last updated: 2026-12-03. Current state only; history lives in `docs/history/STA
 - `763223e`: Stage 5.3.4 vehicle profile lifecycle accepted; CI run `47046519629` passed 354 XCTest / 28 suites with 0 failures and created the unsigned iPhone IPA.
 - `e13a9a3`: Stage 5.3.5.1 vehicle profile draft accepted; CI run `47064694881` passed 375/375 XCTest across 29 suites with 0 failures and 0 skipped, `VehicleProfileDraftTests` 21/21, and created an unsigned iPhone IPA validated as a ZIP.
 - Docs follow-up: Stage 5.3.5.1 acceptance record only; no source, workflow, agent or OmniRoute changes.
+- Working tree: Stage 5.3.5.2 editor, 17 tests, 392/30 CI inventory and documentation are uncommitted; no CI run exists for this slice.
 - `09d3f0f`: add vehicle profile application composition (use case, AppContainer wiring, 7 tests).
 - `8a0591e`: add vehicle profile persistence (Application port, JSON store, 7 tests).
 - `19ccde3`: add vehicle profile domain model and 9 validation tests.
```

**stderr:**

```
warning: in the working copy of 'DEVELOPMENT_STATE.md', LF will be replaced by CRLF the next time Git touches it
```

**Exit code:** `0`

### PROJECT_CONTEXT.md

```diff
diff --git a/PROJECT_CONTEXT.md b/PROJECT_CONTEXT.md
index 01133a5..7a17ac3 100644
--- a/PROJECT_CONTEXT.md
+++ b/PROJECT_CONTEXT.md
@@ -59,6 +59,7 @@ architecture, OBD/ELM327 protocol or safety decisions.
   - `App` — `AppContainer` composition root and `CamryDiagApp` root view.
 - All layers compile into one target; do not assume module isolation.
 - Vehicle profile lifecycle is presentation-owned: `VehicleProfileViewModel` loads, reloads and saves through `VehicleProfileUseCase`; it exposes `loading`/`empty`/`loaded`/`failed` and does not auto-create a profile. Profile data is not used for OBD identity detection, PID discovery, reports or logging; VIN is not displayed.
+- Vehicle creation starts from the empty state: `ContentView` presents a sheet with `VehicleProfileEditorView`; the editor keeps form values, maps `VehicleProfileDraft` validation errors to fields, and saves through the existing `VehicleProfileViewModel` and use case. Save guards require the empty editor state, preventing the create flow from overwriting an existing profile. Only creation is in scope; editing an existing profile is not implemented.

 ## Implemented read-only OBD support
 - Mode 01 PIDs `010C`, `0105`, `010D`; generic supported-PID bitmap discovery `0100`–`01E0`.
@@ -82,7 +83,7 @@ architecture, OBD/ELM327 protocol or safety decisions.

 ## Verified vs unverified facts
 - Verified standard behavior: OBD-II service/PID semantics and generic-module limitations above; ELM327 serial framing requirements.
-- Verified by project tests/CI: parsers, framing, initialization, DTC, freeze-frame, logging and vehicle-profile lifecycle behavior. Stage 5.3.4 is ACCEPTED at `763223ea59a3c25389e7961607d9b43ac2a0e956`, verified by GitHub Actions run `47046519629` with 354 XCTest across 28 suites and an unsigned iPhone IPA. Stage 5.3.5.1 is ACCEPTED at implementation commit `e13a9a3ed4000fe312b60a64832dc3c8de63e476`, verified by run `47064694881` with 375/375 XCTest across 29 suites (0 failures, 0 skipped), `VehicleProfileDraftTests` 21/21, iOS build SUCCESS, and an unsigned iPhone IPA validated as a ZIP. The IPA is not signed or installable; a docs-only acceptance follow-up is separate from the implementation commit.
+- Verified by project tests/CI: parsers, framing, initialization, DTC, freeze-frame, logging and vehicle-profile lifecycle behavior. Stage 5.3.4 is ACCEPTED at `763223ea59a3c25389e7961607d9b43ac2a0e956`, verified by GitHub Actions run `47046519629` with 354 XCTest across 28 suites and an unsigned iPhone IPA. Stage 5.3.5.1 is ACCEPTED at implementation commit `e13a9a3ed4000fe312b60a64832dc3c8de63e476`, verified by run `47064694881` with 375/375 XCTest across 29 suites (0 failures, 0 skipped), `VehicleProfileDraftTests` 21/21, iOS build SUCCESS, and an unsigned iPhone IPA validated as a ZIP. The IPA is not signed or installable; a docs-only acceptance follow-up is separate from the implementation commit. Stage 5.3.5.2 adds the empty-state creation editor and 17 tests, with the CI inventory updated to 392 XCTest / 30 suites. Its final review is PASS WITH NOTES, but it is uncommitted, unpublished on remote, not CI-run, not compilation/test-confirmed and not accepted.
 - Fixtures in `OBDParserFixtures.swift` and the other test fixtures are synthetic/deterministic; they are not claimed as real vehicle captures.
 - Unverified: Toyota-specific PIDs, scaling, ECU addresses/calibration and enhanced diagnostics; real adapter firmware/AT-command support; real Camry values; adapter IP/port; ABS/SRS/TCM/body access; any successful vehicle session.
 - Never claim compatibility with this Camry until reproducible tests and actual adapter/vehicle evidence exist.
```

**stderr:**

```
warning: in the working copy of 'PROJECT_CONTEXT.md', LF will be replaced by CRLF the next time Git touches it
```

**Exit code:** `0`

### docs/history/STATUS_LOG.md

```diff
diff --git a/docs/history/STATUS_LOG.md b/docs/history/STATUS_LOG.md
index db72aa7..0253759 100644
--- a/docs/history/STATUS_LOG.md
+++ b/docs/history/STATUS_LOG.md
@@ -118,7 +118,9 @@ Stage 5.3.3 added `VehicleProfileUseCase`, wired the profile store through `AppC

 Stage 5.3.4 is ACCEPTED at commit `763223ea59a3c25389e7961607d9b43ac2a0e956`. It adds `VehicleProfileViewModel` with `loading`/`empty`/`loaded`/`failed`, one-time loading, reload and save handling, wires it through `AppContainer`, `CamryDiagApp` and the dynamic `ContentView` vehicle card, and adds 11 lifecycle tests plus one `AppContainer` injection test. GitHub Actions run `47046519629` passed `354` XCTest across `28` suites with 0 failures, iOS build SUCCESS, and created the unsigned iPhone IPA. Domain, Persistence, OBD/ELM327, PID discovery, decoding, reporting, `DiagnosticLogViewModel`, `.opencode/agents/` and OmniRoute were not changed.

-Stage 5.3.5 Vehicle Profile Editor remains incomplete: Stage 5.3.5.2 has not started. Stage 5.3.5.1 is ACCEPTED at implementation commit `e13a9a3ed4000fe312b60a64832dc3c8de63e476`, which adds `VehicleProfileDraft`, 21 tests and the 375/29 CI inventory. GitHub Actions run `47064694881` passed 375/375 XCTest across 29 suites with 0 failures and 0 skipped, `VehicleProfileDraftTests` 21/21, iOS build SUCCESS, and an unsigned iPhone IPA validated as a ZIP (626605 bytes; no `_CodeSignature` or embedded `mobileprovision`; executable and `Info.plist` present). The IPA is not signed and is not ready for installation. A separate docs-only acceptance follow-up records this status; it is not part of the implementation commit.
+At the Stage 5.3.5.1 acceptance point, Stage 5.3.5.2 had not started. Stage 5.3.5.1 is ACCEPTED at implementation commit `e13a9a3ed4000fe312b60a64832dc3c8de63e476`, which adds `VehicleProfileDraft`, 21 tests and the 375/29 CI inventory. GitHub Actions run `47064694881` passed 375/375 XCTest across 29 suites with 0 failures and 0 skipped, `VehicleProfileDraftTests` 21/21, iOS build SUCCESS, and an unsigned iPhone IPA validated as a ZIP (626605 bytes; no `_CodeSignature` or embedded `mobileprovision`; executable and `Info.plist` present). The IPA is not signed and is not ready for installation. A separate docs-only acceptance follow-up records this status; it is not part of the implementation commit.
+
+Stage 5.3.5.2 Vehicle creation from empty state is IMPLEMENTED in the working tree, with FINAL REVIEW PASS WITH NOTES, PENDING CI. It is not accepted, not committed, not published on remote and has no CI evidence. It adds `VehicleProfileEditorView`, an empty-state “Добавить автомобиль” sheet, editor draft/field-error/save handling in `VehicleProfileViewModel`, and `VehicleProfileEditorTests` (17 tests). Save guards require the empty editor state, preventing the create flow from overwriting an existing profile. The current CI inventory expects 392 XCTest cases across 30 suites. CI was not run for this slice because the changes are not on remote; compilation and XCTest are unconfirmed. No commit or push was performed; it must be published and CI-verified before acceptance.

 ## Immediate next actions (historical, from initial handoff)
 1. Inspect current workspace and report actual path.
```

**stderr:**

```
warning: in the working copy of 'docs/history/STATUS_LOG.md', LF will be replaced by CRLF the next time Git touches it
```

**Exit code:** `0`

### 2.2 New untracked Swift files — full current content

#### CamryDiag/Presentation/VehicleProfileEditorView.swift

**Status:** untracked; full current file content follows.

```swift
import SwiftUI
import UIKit

struct VehicleProfileEditorView: View {
    @ObservedObject var profileViewModel: VehicleProfileViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Обязательные поля") {
                    textField(
                        "Название",
                        text: $profileViewModel.editorDraft.displayName,
                        field: .displayName
                    )
                    textField(
                        "Марка",
                        text: $profileViewModel.editorDraft.make,
                        field: .make
                    )
                    textField(
                        "Модель",
                        text: $profileViewModel.editorDraft.model,
                        field: .model
                    )
                    textField(
                        "Поколение",
                        text: $profileViewModel.editorDraft.generation,
                        field: .generation
                    )
                    textField(
                        "Год модели",
                        text: $profileViewModel.editorDraft.modelYearText,
                        field: .modelYear,
                        keyboardType: .numberPad
                    )
                    textField(
                        "Код двигателя",
                        text: $profileViewModel.editorDraft.engineCode,
                        field: .engineCode
                    )
                    textField(
                        "Объём двигателя, л",
                        text: $profileViewModel.editorDraft.displacementText,
                        field: .displacementLiters,
                        keyboardType: .decimalPad
                    )
                }

                Section("Необязательные поля") {
                    textField(
                        "Рынок",
                        text: $profileViewModel.editorDraft.market,
                        field: .market
                    )
                    textField(
                        "Комплектация",
                        text: $profileViewModel.editorDraft.trim,
                        field: .trim
                    )
                    textField(
                        "VIN",
                        text: $profileViewModel.editorDraft.vin,
                        field: .vin,
                        keyboardType: .asciiCapable,
                        capitalization: .characters,
                        disablesAutocorrection: true
                    )
                }

                if let saveError = profileViewModel.saveError {
                    Section {
                        Label(saveError, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Новый автомобиль")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        profileViewModel.dismissEditor()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        profileViewModel.saveEditorDraft()
                    }
                }
            }
        }
    }

    private func textField(
        _ title: String,
        text: Binding<String>,
        field: VehicleProfileDraftField,
        keyboardType: UIKeyboardType = .default,
        capitalization: TextInputAutocapitalization = .sentences,
        disablesAutocorrection: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(
                title,
                text: Binding(
                    get: { text.wrappedValue },
                    set: { newValue in
                        text.wrappedValue = newValue
                        profileViewModel.clearEditorError(for: field)
                    }
                )
            )
            .keyboardType(keyboardType)
            .textInputAutocapitalization(capitalization)
            .autocorrectionDisabled(disablesAutocorrection)
            if let error = profileViewModel.editorError(for: field) {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }
}
```

#### CamryDiagTests/VehicleProfileEditorTests.swift

**Status:** untracked; full current file content follows.

```swift
import Foundation
import XCTest
@testable import CamryDiag

private final class FakeEditorProfileStore: VehicleProfileStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storedProfile: VehicleProfile?
    private var savedProfile: VehicleProfile?
    private var saveError: Error?
    private var saveCalls = 0

    func setStoredProfile(_ profile: VehicleProfile?) {
        lock.lock()
        storedProfile = profile
        lock.unlock()
    }

    func setSaveError(_ error: Error?) {
        lock.lock()
        saveError = error
        lock.unlock()
    }

    func currentSavedProfile() -> VehicleProfile? {
        lock.lock()
        defer { lock.unlock() }
        return savedProfile
    }

    func saveCallCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return saveCalls
    }

    func load() throws -> VehicleProfile? {
        lock.lock()
        defer { lock.unlock() }
        return storedProfile
    }

    func save(_ profile: VehicleProfile) throws {
        lock.lock()
        defer { lock.unlock() }
        saveCalls += 1
        if let saveError {
            throw saveError
        }
        savedProfile = profile
    }
}

@MainActor
final class VehicleProfileEditorTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    func testOpeningEditorFromEmptyState() {
        let (viewModel, _) = makeEmptyViewModel()

        viewModel.presentCreateEditor()

        XCTAssertTrue(viewModel.isEditorPresented)
        XCTAssertEqual(viewModel.editorDraft, VehicleProfileDraft())
        XCTAssertTrue(viewModel.editorFieldErrors.isEmpty)
        XCTAssertNil(viewModel.saveError)
    }

    func testSuccessfulCreationPersistsProfileAndClosesEditor() {
        let (viewModel, store) = makeEmptyViewModel()
        let expected = makeExpectedProfile()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()

        XCTAssertTrue(viewModel.saveEditorDraft())
        XCTAssertFalse(viewModel.isEditorPresented)
        XCTAssertEqual(store.currentSavedProfile(), expected)
        XCTAssertEqual(store.saveCallCount(), 1)
        XCTAssertNil(viewModel.saveError)
        XCTAssertTrue(viewModel.editorFieldErrors.isEmpty)
    }

    func testCreationUsesUserConfirmedSource() {
        let (viewModel, store) = makeEmptyViewModel()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()
        XCTAssertTrue(viewModel.saveEditorDraft())

        XCTAssertEqual(store.currentSavedProfile()?.source, VehicleProfileSource.userConfirmed)
    }

    func testCreationUsesInjectedUpdatedAt() {
        let (viewModel, store) = makeEmptyViewModel()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()
        XCTAssertTrue(viewModel.saveEditorDraft())

        XCTAssertEqual(store.currentSavedProfile()?.updatedAt, fixedDate)
    }

    func testSuccessfulCreationPublishesLoadedState() {
        let (viewModel, _) = makeEmptyViewModel()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()
        XCTAssertTrue(viewModel.saveEditorDraft())

        XCTAssertEqual(viewModel.state, .loaded(makeExpectedProfile()))
    }

    func testSuccessfulCreationPublishesProfileForMainCard() {
        let (viewModel, _) = makeEmptyViewModel()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()
        XCTAssertTrue(viewModel.saveEditorDraft())

        guard case .loaded(let profile) = viewModel.state else {
            return XCTFail("Expected loaded profile state")
        }
        XCTAssertEqual(profile.displayName, "Toyota Camry XV50")
        XCTAssertEqual(profile.make, "Toyota")
        XCTAssertEqual(profile.model, "Camry")
        XCTAssertEqual(profile.generation, "XV50")
    }

    func testRequiredFieldValidationErrorsAreMappedToFields() {
        let cases: [(VehicleProfileDraftField, (inout VehicleProfileDraft) -> Void)] = [
            (.displayName, { $0.displayName = " \n" }),
            (.make, { $0.make = "" }),
            (.model, { $0.model = "\t" }),
            (.generation, { $0.generation = "  " }),
            (.engineCode, { $0.engineCode = "\n" })
        ]

        for (field, mutate) in cases {
            let (viewModel, store) = makeEmptyViewModel()
            var draft = makeValidDraft()
            mutate(&draft)
            viewModel.presentCreateEditor()
            viewModel.editorDraft = draft

            XCTAssertFalse(viewModel.saveEditorDraft())
            XCTAssertNotNil(viewModel.editorError(for: field))
            XCTAssertTrue(viewModel.isEditorPresented)
            XCTAssertEqual(viewModel.state, .empty)
            XCTAssertEqual(store.saveCallCount(), 0)
        }
    }

    func testInvalidModelYearMapsToModelYearField() {
        for yearText in ["abc", "2013.0", "1899", "2101"] {
            let (viewModel, store) = makeEmptyViewModel()
            viewModel.presentCreateEditor()
            viewModel.editorDraft = makeValidDraft()
            viewModel.editorDraft.modelYearText = yearText

            XCTAssertFalse(viewModel.saveEditorDraft())
            XCTAssertNotNil(viewModel.editorError(for: .modelYear))
            XCTAssertTrue(viewModel.isEditorPresented)
            XCTAssertEqual(store.saveCallCount(), 0)
        }
    }

    func testInvalidDisplacementMapsToDisplacementField() {
        for displacementText in ["abc", "0", "-1"] {
            let (viewModel, store) = makeEmptyViewModel()
            viewModel.presentCreateEditor()
            viewModel.editorDraft = makeValidDraft()
            viewModel.editorDraft.displacementText = displacementText

            XCTAssertFalse(viewModel.saveEditorDraft())
            XCTAssertNotNil(viewModel.editorError(for: .displacementLiters))
            XCTAssertTrue(viewModel.isEditorPresented)
            XCTAssertEqual(store.saveCallCount(), 0)
        }
    }

    func testInvalidVINMapsToVINField() {
        for vin in [
            "1HGCM82633A00435",
            "1HGCM82633A00435I",
            "1HGCM82633A0043\u{017F}"
        ] {
            let (viewModel, store) = makeEmptyViewModel()
            viewModel.presentCreateEditor()
            viewModel.editorDraft = makeValidDraft()
            viewModel.editorDraft.vin = vin

            XCTAssertFalse(viewModel.saveEditorDraft())
            XCTAssertNotNil(viewModel.editorError(for: .vin))
            XCTAssertTrue(viewModel.isEditorPresented)
            XCTAssertEqual(store.saveCallCount(), 0)
        }
    }

    func testDisplacementCommaIsSupportedWhenCreating() {
        let (viewModel, store) = makeEmptyViewModel()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()
        viewModel.editorDraft.displacementText = "2,5"

        XCTAssertTrue(viewModel.saveEditorDraft())
        XCTAssertEqual(store.currentSavedProfile()?.displacementLiters, 2.5)
        XCTAssertEqual(viewModel.state, .loaded(makeExpectedProfile(displacementLiters: 2.5)))
    }

    func testInvalidDraftDoesNotCallSaveOrStorage() {
        let (viewModel, store) = makeEmptyViewModel()
        var draft = makeValidDraft()
        draft.displayName = " "
        viewModel.presentCreateEditor()
        viewModel.editorDraft = draft

        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 0)
        XCTAssertNil(store.currentSavedProfile())
        XCTAssertEqual(viewModel.state, .empty)
        XCTAssertTrue(viewModel.isEditorPresented)
        XCTAssertEqual(viewModel.editorDraft, draft)
    }

    func testStorageErrorPreservesFormAndEmptyState() throws {
        let (viewModel, store) = makeEmptyViewModel()
        let draft = makeValidDraft()
        store.setSaveError(VehicleProfileStoreError.writeFailed)
        viewModel.presentCreateEditor()
        viewModel.editorDraft = draft

        XCTAssertFalse(viewModel.saveEditorDraft())

        let message = try XCTUnwrap(VehicleProfileStoreError.writeFailed.errorDescription)
        XCTAssertTrue(viewModel.isEditorPresented)
        XCTAssertEqual(viewModel.editorDraft, draft)
        XCTAssertEqual(viewModel.state, .empty)
        XCTAssertEqual(viewModel.saveError, message)
        XCTAssertNil(store.currentSavedProfile())
        XCTAssertEqual(store.saveCallCount(), 1)
    }

    func testSaveCanBeRetriedAfterStorageError() {
        let (viewModel, store) = makeEmptyViewModel()
        store.setSaveError(VehicleProfileStoreError.writeFailed)
        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()

        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 1)

        store.setSaveError(nil)

        XCTAssertTrue(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 2)
        XCTAssertEqual(store.currentSavedProfile(), makeExpectedProfile())
        XCTAssertEqual(viewModel.state, .loaded(makeExpectedProfile()))
        XCTAssertFalse(viewModel.isEditorPresented)
        XCTAssertNil(viewModel.saveError)
    }

    func testSaveEditorDraftIsRejectedWhenStateIsLoaded() {
        let existingProfile = makeExpectedProfile()
        let (viewModel, store) = makeLoadedViewModel(profile: existingProfile)
        viewModel.editorDraft = makeValidDraft()
        viewModel.isEditorPresented = true

        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 0)
        XCTAssertEqual(viewModel.state, .loaded(existingProfile))
    }

    func testSaveEditorDraftIsRejectedWhenEditorIsClosed() {
        let (viewModel, store) = makeEmptyViewModel()
        viewModel.editorDraft = makeValidDraft()

        XCTAssertFalse(viewModel.isEditorPresented)
        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 0)
        XCTAssertEqual(viewModel.state, .empty)
        XCTAssertNil(store.currentSavedProfile())
    }

    func testRejectedLoadedSaveDoesNotReplaceExistingProfile() {
        let existingProfile = makeExpectedProfile()
        let (viewModel, store) = makeLoadedViewModel(profile: existingProfile)
        viewModel.editorDraft = makeValidDraft()
        viewModel.isEditorPresented = true

        XCTAssertFalse(viewModel.saveEditorDraft())

        guard case .loaded(let profile) = viewModel.state else {
            return XCTFail("Expected loaded profile state")
        }
        let storedProfile = try? store.load()
        XCTAssertEqual(profile, existingProfile)
        XCTAssertEqual(storedProfile, existingProfile)
        XCTAssertEqual(store.saveCallCount(), 0)
    }

    private func makeEmptyViewModel() -> (VehicleProfileViewModel, FakeEditorProfileStore) {
        let store = FakeEditorProfileStore()
        let date = fixedDate
        let viewModel = VehicleProfileViewModel(
            useCase: VehicleProfileUseCase(store: store),
            now: { date }
        )
        viewModel.loadIfNeeded()
        XCTAssertEqual(viewModel.state, .empty)
        return (viewModel, store)
    }

    private func makeLoadedViewModel(
        profile: VehicleProfile
    ) -> (VehicleProfileViewModel, FakeEditorProfileStore) {
        let store = FakeEditorProfileStore()
        store.setStoredProfile(profile)
        let date = fixedDate
        let viewModel = VehicleProfileViewModel(
            useCase: VehicleProfileUseCase(store: store),
            now: { date }
        )
        viewModel.loadIfNeeded()
        XCTAssertEqual(viewModel.state, .loaded(profile))
        return (viewModel, store)
    }

    private func makeValidDraft() -> VehicleProfileDraft {
        var draft = VehicleProfileDraft()
        draft.displayName = "Toyota Camry XV50"
        draft.make = "Toyota"
        draft.model = "Camry"
        draft.generation = "XV50"
        draft.modelYearText = "2013"
        draft.engineCode = "1AZ-FE"
        draft.displacementText = "2.0"
        return draft
    }

    private func makeExpectedProfile(
        displacementLiters: Double = 2.0
    ) -> VehicleProfile {
        VehicleProfile(
            displayName: "Toyota Camry XV50",
            make: "Toyota",
            model: "Camry",
            generation: "XV50",
            modelYear: 2013,
            engineCode: "1AZ-FE",
            displacementLiters: displacementLiters,
            market: nil,
            trim: nil,
            vin: nil,
            source: .userConfirmed,
            updatedAt: fixedDate
        )
    }
}
```

## 3. Dependency and contract context — full current source

### CamryDiag/Presentation/VehicleProfileViewModel.swift

**SHA-256:** `8a6e25ede025d5ff8ff4b48ae9c6d79c08928846ab5a773585990c025b9932dd`

```swift
import Foundation
import Combine

enum VehicleProfileState: Equatable, Sendable {
    case loading
    case empty
    case loaded(VehicleProfile)
    case failed(String)
}

@MainActor
final class VehicleProfileViewModel: ObservableObject {
    @Published private(set) var state: VehicleProfileState = .loading
    @Published private(set) var saveError: String?
    @Published private(set) var editorFieldErrors: [VehicleProfileDraftField: String] = [:]
    @Published var isEditorPresented = false
    @Published var editorDraft = VehicleProfileDraft()

    private let useCase: VehicleProfileUseCaseProtocol
    private let now: () -> Date
    private var loadAttempted = false

    init(
        useCase: VehicleProfileUseCaseProtocol,
        now: @escaping () -> Date = { Date() }
    ) {
        self.useCase = useCase
        self.now = now
    }

    func presentCreateEditor() {
        guard case .empty = state else { return }
        editorDraft = VehicleProfileDraft()
        editorFieldErrors = [:]
        saveError = nil
        isEditorPresented = true
    }

    func dismissEditor() {
        isEditorPresented = false
        editorFieldErrors = [:]
        saveError = nil
    }

    @discardableResult
    func saveEditorDraft() -> Bool {
        guard case .empty = state else { return false }
        guard isEditorPresented else { return false }

        editorFieldErrors = [:]
        saveError = nil

        let profile: VehicleProfile
        do {
            profile = try editorDraft.makeProfile(updatedAt: now())
        } catch let error as VehicleProfileDraftError {
            editorFieldErrors[error.field] = error.errorDescription
                ?? "Проверьте значение поля."
            return false
        } catch {
            saveError = saveErrorMessage(for: error)
            return false
        }

        save(profile)
        guard saveError == nil else { return false }
        isEditorPresented = false
        return true
    }

    func editorError(for field: VehicleProfileDraftField) -> String? {
        editorFieldErrors[field]
    }

    func clearEditorError(for field: VehicleProfileDraftField) {
        editorFieldErrors[field] = nil
    }

    func loadIfNeeded() {
        guard !loadAttempted else { return }
        loadAttempted = true
        load()
    }

    func reload() {
        loadAttempted = true
        load()
    }

    func save(_ profile: VehicleProfile) {
        saveError = nil
        do {
            try useCase.save(profile)
            state = .loaded(profile)
        } catch {
            saveError = saveErrorMessage(for: error)
        }
    }

    private func load() {
        state = .loading
        do {
            let profile = try useCase.load()
            saveError = nil
            if let profile {
                state = .loaded(profile)
            } else {
                state = .empty
            }
        } catch {
            state = .failed(loadErrorMessage(for: error))
        }
    }

    private func loadErrorMessage(for error: Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription {
            return description
        }
        return "Не удалось загрузить профиль автомобиля."
    }

    private func saveErrorMessage(for error: Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription {
            return description
        }
        return "Не удалось сохранить профиль автомобиля."
    }
}
```

### CamryDiag/Presentation/VehicleProfileEditorView.swift

**SHA-256:** `816ae78bf8f197aaf7111fa3a9e7768f7bbbfc3e3ceda613087c99a2c83e3df9`

```swift
import SwiftUI
import UIKit

struct VehicleProfileEditorView: View {
    @ObservedObject var profileViewModel: VehicleProfileViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Обязательные поля") {
                    textField(
                        "Название",
                        text: $profileViewModel.editorDraft.displayName,
                        field: .displayName
                    )
                    textField(
                        "Марка",
                        text: $profileViewModel.editorDraft.make,
                        field: .make
                    )
                    textField(
                        "Модель",
                        text: $profileViewModel.editorDraft.model,
                        field: .model
                    )
                    textField(
                        "Поколение",
                        text: $profileViewModel.editorDraft.generation,
                        field: .generation
                    )
                    textField(
                        "Год модели",
                        text: $profileViewModel.editorDraft.modelYearText,
                        field: .modelYear,
                        keyboardType: .numberPad
                    )
                    textField(
                        "Код двигателя",
                        text: $profileViewModel.editorDraft.engineCode,
                        field: .engineCode
                    )
                    textField(
                        "Объём двигателя, л",
                        text: $profileViewModel.editorDraft.displacementText,
                        field: .displacementLiters,
                        keyboardType: .decimalPad
                    )
                }

                Section("Необязательные поля") {
                    textField(
                        "Рынок",
                        text: $profileViewModel.editorDraft.market,
                        field: .market
                    )
                    textField(
                        "Комплектация",
                        text: $profileViewModel.editorDraft.trim,
                        field: .trim
                    )
                    textField(
                        "VIN",
                        text: $profileViewModel.editorDraft.vin,
                        field: .vin,
                        keyboardType: .asciiCapable,
                        capitalization: .characters,
                        disablesAutocorrection: true
                    )
                }

                if let saveError = profileViewModel.saveError {
                    Section {
                        Label(saveError, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Новый автомобиль")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        profileViewModel.dismissEditor()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        profileViewModel.saveEditorDraft()
                    }
                }
            }
        }
    }

    private func textField(
        _ title: String,
        text: Binding<String>,
        field: VehicleProfileDraftField,
        keyboardType: UIKeyboardType = .default,
        capitalization: TextInputAutocapitalization = .sentences,
        disablesAutocorrection: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(
                title,
                text: Binding(
                    get: { text.wrappedValue },
                    set: { newValue in
                        text.wrappedValue = newValue
                        profileViewModel.clearEditorError(for: field)
                    }
                )
            )
            .keyboardType(keyboardType)
            .textInputAutocapitalization(capitalization)
            .autocorrectionDisabled(disablesAutocorrection)
            if let error = profileViewModel.editorError(for: field) {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }
}
```

### CamryDiag/Presentation/VehicleProfileDraft.swift

**SHA-256:** `617c4781b12416bbb92bd81af3de91296d4232b9f72b380363d99588b9449b28`

```swift
import Foundation

enum VehicleProfileDraftField: String, CaseIterable, Hashable, Sendable {
    case displayName
    case make
    case model
    case generation
    case modelYear
    case engineCode
    case displacementLiters
    case market
    case trim
    case vin
}

enum VehicleProfileDraftError: Error, Equatable, Sendable, LocalizedError {
    case invalidModelYear
    case invalidDisplacement
    case validation(field: VehicleProfileDraftField, error: VehicleProfileValidationError)

    var field: VehicleProfileDraftField {
        switch self {
        case .invalidModelYear:
            return .modelYear
        case .invalidDisplacement:
            return .displacementLiters
        case .validation(let field, _):
            return field
        }
    }

    var domainError: VehicleProfileValidationError? {
        guard case .validation(_, let error) = self else {
            return nil
        }
        return error
    }

    var errorDescription: String? {
        switch self {
        case .invalidModelYear:
            return "Год модели должен быть целым числом."
        case .invalidDisplacement:
            return "Объём двигателя должен быть числом."
        case .validation(_, let error):
            return error.errorDescription
        }
    }
}

struct VehicleProfileDraft: Equatable, Sendable {
    var displayName: String
    var make: String
    var model: String
    var generation: String
    var modelYearText: String
    var engineCode: String
    var displacementText: String
    var market: String
    var trim: String
    var vin: String

    private let source: VehicleProfileSource

    init() {
        self.displayName = ""
        self.make = ""
        self.model = ""
        self.generation = ""
        self.modelYearText = ""
        self.engineCode = ""
        self.displacementText = ""
        self.market = ""
        self.trim = ""
        self.vin = ""
        self.source = .userConfirmed
    }

    init(profile: VehicleProfile) {
        self.displayName = profile.displayName
        self.make = profile.make
        self.model = profile.model
        self.generation = profile.generation
        self.modelYearText = String(profile.modelYear)
        self.engineCode = profile.engineCode
        self.displacementText = Self.displacementText(for: profile.displacementLiters)
        self.market = profile.market ?? ""
        self.trim = profile.trim ?? ""
        self.vin = profile.vin ?? ""
        self.source = profile.source
    }

    /// Returns the first validation error encountered.
    ///
    /// Year and displacement parse errors are reported before the Domain
    /// validation, which remains fail-fast.
    func makeProfile(updatedAt: Date) throws -> VehicleProfile {
        let profile = VehicleProfile(
            displayName: Self.trimmed(displayName),
            make: Self.trimmed(make),
            model: Self.trimmed(model),
            generation: Self.trimmed(generation),
            modelYear: try modelYear(),
            engineCode: Self.trimmed(engineCode),
            displacementLiters: try displacementLiters(),
            market: Self.optionalValue(market),
            trim: Self.optionalValue(trim),
            vin: try Self.optionalVIN(vin),
            source: source,
            updatedAt: updatedAt
        )

        do {
            try profile.validate()
        } catch let error as VehicleProfileValidationError {
            throw VehicleProfileDraftError.validation(
                field: Self.field(for: error),
                error: error
            )
        }

        return profile
    }

    private func modelYear() throws -> Int {
        guard let value = Int(Self.trimmed(modelYearText)) else {
            throw VehicleProfileDraftError.invalidModelYear
        }
        return value
    }

    private func displacementLiters() throws -> Double {
        let normalized = Self.trimmed(displacementText)
            .replacingOccurrences(of: ",", with: ".")

        guard let value = Double(normalized) else {
            throw VehicleProfileDraftError.invalidDisplacement
        }
        return value
    }

    private static func trimmed(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func optionalValue(_ value: String) -> String? {
        let value = trimmed(value)
        return value.isEmpty ? nil : value
    }

    private static func optionalVIN(_ value: String) throws -> String? {
        let value = trimmed(value)
        guard !value.isEmpty else { return nil }
        guard value.unicodeScalars.allSatisfy({ $0.value <= 0x7F }) else {
            throw VehicleProfileDraftError.validation(
                field: .vin,
                error: .invalidVIN
            )
        }
        return value.uppercased()
    }

    private static func displacementText(for value: Double) -> String {
        String(value)
    }

    private static func field(
        for error: VehicleProfileValidationError
    ) -> VehicleProfileDraftField {
        switch error {
        case .emptyDisplayName:
            return .displayName
        case .emptyMake:
            return .make
        case .emptyModel:
            return .model
        case .emptyGeneration:
            return .generation
        case .emptyEngineCode:
            return .engineCode
        case .emptyMarket:
            return .market
        case .emptyTrim:
            return .trim
        case .invalidVIN:
            return .vin
        case .modelYearOutOfRange:
            return .modelYear
        case .invalidDisplacement:
            return .displacementLiters
        }
    }
}
```

### CamryDiag/Presentation/ContentView.swift

**SHA-256:** `e83be51ca9bb50c5ec78b8713fceedd2a0bde955436b4c28695945656e1532b7`

```swift
import Foundation
import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: DiagnosticsViewModel
    @ObservedObject var logViewModel: DiagnosticLogViewModel
    @ObservedObject var profileViewModel: VehicleProfileViewModel
    @State private var host = ""
    @State private var port = ""
    @State private var freezeFrameFrame = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    vehicleCard
                    connectionCard
                    pidSupportCard
                    liveCard
                    diagnosticsCard
                    freezeFrameCard
                    reportCard
                    logCard
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("CamryDiag")
            .onAppear { profileViewModel.loadIfNeeded() }
            .sheet(isPresented: $profileViewModel.isEditorPresented) {
                VehicleProfileEditorView(profileViewModel: profileViewModel)
            }
        }
    }

    private var vehicleCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            switch profileViewModel.state {
            case .loading:
                Text("Профиль автомобиля").font(.headline)
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Загрузка профиля…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            case .empty:
                Text("Добавьте автомобиль").font(.headline)
                Text("Профиль автомобиля ещё не настроен.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Добавить автомобиль") {
                    profileViewModel.presentCreateEditor()
                }
                .buttonStyle(.borderedProminent)
            case .loaded(let profile):
                Text(profile.displayName).font(.headline)
                Text("\(profile.modelYear) • \(String(format: "%.1f", profile.displacementLiters)) л • \(profile.engineCode)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            case .failed(let message):
                Text("Не удалось загрузить профиль").font(.headline)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Повторить") {
                    profileViewModel.reload()
                }
                .buttonStyle(.bordered)
            }
            Text("Персональный диагностический сканер")
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(viewModel.isConnected ? "Подключено" : "Нет соединения",
                      systemImage: viewModel.isConnected ? "wifi" : "wifi.slash")
                Spacer()
                Circle().fill(viewModel.isConnected ? .green : .gray).frame(width: 9, height: 9)
            }
            HStack {
                TextField("IP адаптера", text: $host)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.numbersAndPunctuation)
                    .textFieldStyle(.roundedBorder)
                TextField("Порт", text: $port)
                    .keyboardType(.numberPad)
                    .frame(width: 85)
                    .textFieldStyle(.roundedBorder)
            }
            Button(viewModel.busy ? "Подождите…" : (viewModel.isConnected ? "Отключить" : "Подключить")) {
                guard !viewModel.busy else { return }
                Task { await viewModel.toggleConnection(host: host, port: port) }
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.busy)
            Text(viewModel.statusText).font(.caption).foregroundStyle(.secondary)
            Text("Инициализация: \(viewModel.initializationStatus)")
                .font(.caption).foregroundStyle(.secondary)
            Text("Адаптер по его ответу: \(viewModel.adapterIdentification)")
                .font(.caption).foregroundStyle(.secondary)
            Text("Протокол до запроса: \(viewModel.protocolBefore)")
                .font(.caption).foregroundStyle(.secondary)
            Text("Протокол после запроса: \(viewModel.protocolAfter)")
                .font(.caption).foregroundStyle(.secondary)
            Text("Ошибка инициализации: \(viewModel.initializationError)")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var liveCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Параметры двигателя").font(.headline)
                Spacer()
                Button("Обновить") {
                    guard !viewModel.busy else { return }
                    Task { await viewModel.refreshLiveData() }
                }
                    .disabled(!viewModel.isConnected || viewModel.busy)
            }
            if viewModel.parameterReadings.isEmpty {
                HStack(spacing: 10) {
                    metric("Обороты", viewModel.rpm, displayUnit(for: viewModel.rpm, fallback: "об/мин"), "—")
                    metric("ОЖ", viewModel.coolant, displayUnit(for: viewModel.coolant, fallback: "°C"), "—")
                    metric("Скорость", viewModel.speed, displayUnit(for: viewModel.speed, fallback: "км/ч"), "—")
                }
            } else {
                HStack(spacing: 10) {
                    ForEach(OBDParameterID.allCases, id: \.self) { id in
                        if let reading = viewModel.parameterReadings[id] {
                            metric(
                                reading.metadata.presentation.displayName,
                                viewModel.displayValue(for: reading),
                                DiagnosticReportFormatter.liveUnitText(for: reading),
                                viewModel.availabilityText(for: reading)
                            )
                        }
                    }
                }
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private func metric(
        _ title: String,
        _ value: String,
        _ unit: String,
        _ availability: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.bold()).minimumScaleFactor(0.6).lineLimit(1)
            Text(unit).font(.caption2).foregroundStyle(.secondary)
            Text(availability).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func displayUnit(for value: String, fallback: String) -> String {
        switch value {
        case "—", "Н/Д", "Ошибка": return ""
        default: return fallback
        }
    }

    private var diagnosticsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Коды неисправностей").font(.headline)
            Button("Считать коды") {
                guard !viewModel.busy else { return }
                Task { await viewModel.readCodes() }
            }
            .buttonStyle(.bordered)
            .disabled(!viewModel.isConnected || viewModel.busy)

            ForEach(DTCCategory.allCases, id: \.self) { category in
                VStack(alignment: .leading, spacing: 4) {
                    Text(category.displayName).font(.subheadline.bold())
                    Text(viewModel.dtcStatusText(for: category))
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(viewModel.dtcCodes(for: category)) { code in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(code.code).font(.system(.body, design: .monospaced))
                            Text(viewModel.dtcSourceText(for: code))
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text("Очистка ошибок будет добавлена после проверки чтения и сохранения данных.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var pidSupportCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Поддерживаемые PID").font(.headline)
            Button("Определить PID") {
                guard !viewModel.busy else { return }
                Task { await viewModel.refreshPIDSupport() }
            }
            .buttonStyle(.bordered)
            .disabled(!viewModel.isConnected || viewModel.busy)
            Text("Поиск: \(viewModel.pidSupportStatus)")
                .font(.caption).foregroundStyle(.secondary)
            Text("PID: \(viewModel.pidSupportedPIDs)")
                .font(.caption).foregroundStyle(.secondary)
            Text("Ошибка поиска PID: \(viewModel.pidDiscoveryError)")
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var freezeFrameCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Freeze frame").font(.headline)
            Stepper("Кадр \(freezeFrameFrame)", value: $freezeFrameFrame, in: 0...255)
            Button("Считать freeze frame") {
                guard !viewModel.busy else { return }
                Task { await viewModel.readFreezeFrame(frame: UInt8(freezeFrameFrame)) }
            }
            .buttonStyle(.bordered)
            .disabled(!viewModel.isConnected || viewModel.busy)
            Text(viewModel.freezeFrameStatusText())
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                ForEach(viewModel.freezeFrameParameters(), id: \.id) { parameter in
                    metric(
                        parameter.displayName,
                        viewModel.freezeFrameValueText(for: parameter),
                        parameter.numericValue == nil ? "—" : (parameter.unit ?? "—"),
                        viewModel.freezeFrameAvailabilityText(for: parameter)
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var reportCard: some View {
        let report = viewModel.diagnosticReport
        return VStack(alignment: .leading, spacing: 12) {
            Text("Структурированный отчёт").font(.headline)

            reportGroup("Сессия", rows: [
                (label: "Начало", value: reportDateText(report.session.startedAt)),
                (label: "Сформирован", value: reportDateText(report.session.generatedAt)),
                (label: "Соединение", value: report.session.connection.status),
                (label: "Адаптер", value: report.session.adapterIdentification ?? "—"),
                (label: "Протокол до", value: report.session.protocolBefore ?? "—"),
                (label: "Протокол после", value: report.session.protocolAfter ?? "—")
            ])

            reportStatusRow("Инициализация ELM327", report.initialization.status)
            reportGroup("Данные инициализации", rows: [
                (label: "ATI", value: report.initialization.adapterIdentification ?? "—"),
                (label: "ATDP до", value: report.initialization.protocolBefore ?? "—"),
                (label: "ATDP после", value: report.initialization.protocolAfter ?? "—"),
                (label: "ECU", value: DiagnosticReportFormatter.ecuCommunicationText(report.initialization.ecuCommunication)),
                (label: "ECU raw", value: report.initialization.ecuRawResponse ?? "—"),
                (label: "Начало", value: reportDateText(report.initialization.startedAt)),
                (label: "Конец", value: reportDateText(report.initialization.finishedAt))
            ])
            ForEach(report.initialization.commands) { command in
                reportStatusRow(command.command, command.outcome.reportStatus)
            }
            ForEach(Array(report.initialization.transcript.enumerated()), id: \.offset) { _, entry in
                Text("\(entry.command): \(entry.rawResponses.joined(separator: " | "))")
                    .font(.caption2).foregroundStyle(.secondary)
            }

            reportStatusRow("Обнаружение PID", report.pidDiscovery.status)
            reportGroup("Поддержка PID", rows: [
                (label: "Поддерживаемые", value: DiagnosticReportFormatter.pidListText(report.pidDiscovery.supportedPIDs)),
                (label: "Обнаружено", value: reportDateText(report.pidDiscovery.discoveredAt)),
                (label: "Неподтверждённые диапазоны", value: DiagnosticReportFormatter.listText(report.pidDiscovery.unconfirmedRanges)),
                (label: "Кэш", value: report.pidDiscovery.cache.hasCachedReport ? "есть (\(report.pidDiscovery.cache.supportedPIDCount ?? 0))" : "нет")
            ])
            if report.pidDiscovery.processedRanges.isEmpty {
                Text("Обработанные диапазоны PID: —")
                    .font(.caption2).foregroundStyle(.secondary)
            } else {
                ForEach(report.pidDiscovery.processedRanges, id: \.command) { range in
                    Text("\(range.command): \(range.firstPID)-\(range.lastPID) • \(DiagnosticReportFormatter.pidRangeStatusText(range.status))")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }

            reportStatusRow("Live Data", report.liveData.status)
            ForEach(report.liveData.parameters) { parameter in
                reportParameterRow(
                    title: parameter.name,
                    detail: "\(parameter.command) • PID \(String(format: "%02X", parameter.pid)) • \(reportDateText(parameter.receivedAt))",
                    value: reportValueText(parameter.value, unit: parameter.unit),
                    status: parameter.status
                )
            }

            ForEach(report.dtc.categories) { category in
                reportStatusRow("DTC \(category.category.displayName)", category.status)
                reportGroup(
                    "DTC \(category.category.displayName) данные",
                    rows: [
                        (label: "Кодов", value: String(category.count)),
                        (label: "Коды", value: reportCodeText(category.codes)),
                        (label: "Получено", value: reportDateText(category.readAt))
                    ]
                )
            }

            reportStatusRow("Freeze Frame", report.freezeFrame.status)
            reportGroup("Кадр freeze frame", rows: [
                (label: "Доступность", value: DiagnosticReportFormatter.freezeFrameSupportText(report.freezeFrame.support)),
                (label: "Подтверждённые PID", value: DiagnosticReportFormatter.pidListText(report.freezeFrame.supportedPIDs)),
                (label: "Номер кадра", value: report.freezeFrame.frame.map(String.init) ?? "—"),
                (label: "DTC", value: report.freezeFrame.dtc?.code ?? "—"),
                (label: "Источник", value: report.freezeFrame.source?.displayText ?? "—"),
                (label: "Получено", value: reportDateText(report.freezeFrame.receivedAt)),
                (label: "Чтение", value: reportDateText(report.freezeFrame.readAt)),
                (label: "Ошибка", value: report.freezeFrame.error ?? "—")
            ])
            ForEach(report.freezeFrame.parameters) { parameter in
                reportParameterRow(
                    title: parameter.name,
                    detail: "PID \(String(format: "%02X", parameter.pid)) • \(reportDateText(parameter.receivedAt))",
                    value: reportValueText(parameter.value, unit: parameter.unit),
                    status: parameter.status
                )
            }

            Text("Ошибки и предупреждения").font(.subheadline.bold())
            if report.issues.isEmpty {
                Text("Записанных ошибок и предупреждений нет.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(report.issues) { issue in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(DiagnosticReportFormatter.severityText(issue.severity)) • \(DiagnosticReportFormatter.stageText(issue.stage))")
                            .font(.caption.bold())
                            .foregroundStyle(reportIssueColor(issue.severity))
                        Text(issue.message).font(.caption2)
                        Text(issue.source).font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }

            ForEach(report.logs) { log in
                Text("\(DiagnosticReportFormatter.stageText(log.stage)): \(log.text)")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private func reportGroup(_ title: String, rows: [(label: String, value: String)]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.bold())
            ForEach(rows.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(rows[index].label).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text(rows[index].value).font(.caption).multilineTextAlignment(.trailing)
                }
            }
        }
    }

    private func reportStatusRow(_ title: String, _ status: DiagnosticReportStatus) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(.caption)
            Spacer()
            Text(DiagnosticReportFormatter.statusText(status))
                .font(.caption)
                .foregroundStyle(reportStatusColor(status))
        }
    }

    private func reportParameterRow(
        title: String,
        detail: String,
        value: String,
        status: DiagnosticReportStatus
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title).font(.caption)
                Spacer()
                Text(value).font(.caption.bold())
            }
            Text(detail).font(.caption2).foregroundStyle(.secondary)
            Text(DiagnosticReportFormatter.statusText(status))
                .font(.caption2)
                .foregroundStyle(reportStatusColor(status))
        }
    }

    private func reportStatusColor(_ status: DiagnosticReportStatus) -> Color {
        DiagnosticReportFormatter.statusColor(status)
    }

    private func reportIssueColor(_ severity: DiagnosticReportIssueSeverity) -> Color {
        DiagnosticReportFormatter.severityColor(severity)
    }

    private func reportDateText(_ date: Date?) -> String {
        DiagnosticReportFormatter.dateText(date)
    }

    private func reportValueText(_ value: Double?, unit: String?) -> String {
        DiagnosticReportFormatter.valueText(value, unit: unit)
    }

    private func reportCodeText(_ codes: [DiagnosticCode]) -> String {
        DiagnosticReportFormatter.codeText(codes)
    }

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Журнал").font(.headline)
                Spacer()
                NavigationLink("Подробнее") {
                    DiagnosticLogView(viewModel: logViewModel)
                }
                .font(.caption)
            }
            Text(viewModel.log).font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }
}
```

### CamryDiag/Domain/VehicleProfile.swift

**SHA-256:** `f152ea9250ea884966ae13f19b2a1312397db189bf626d9197642081cd4693f0`

```swift
import Foundation

enum VehicleProfileSource: String, CaseIterable, Codable, Equatable, Sendable {
    case userConfirmed
    case adapterRead
    case imported
}

enum VehicleProfileValidationError: Error, Equatable, Sendable, LocalizedError {
    case emptyDisplayName
    case emptyMake
    case emptyModel
    case emptyGeneration
    case emptyEngineCode
    case emptyMarket
    case emptyTrim
    case invalidVIN
    case modelYearOutOfRange(Int)
    case invalidDisplacement(Double)

    var description: String {
        switch self {
        case .emptyDisplayName:
            return "Название профиля не должно быть пустым."
        case .emptyMake:
            return "Марка автомобиля не должна быть пустой."
        case .emptyModel:
            return "Модель автомобиля не должна быть пустой."
        case .emptyGeneration:
            return "Поколение автомобиля не должно быть пустым."
        case .emptyEngineCode:
            return "Код двигателя не должен быть пустым."
        case .emptyMarket:
            return "Рынок должен быть указан как nil или непустая строка."
        case .emptyTrim:
            return "Комплектация должна быть указана как nil или непустая строка."
        case .invalidVIN:
            return "VIN должен содержать ровно 17 ASCII-символов без I, O и Q."
        case .modelYearOutOfRange:
            return "Год модели вне допустимого диапазона \(VehicleProfile.modelYearRange.lowerBound)–\(VehicleProfile.modelYearRange.upperBound)."
        case .invalidDisplacement:
            return "Объём двигателя должен быть положительным конечным числом."
        }
    }

    var errorDescription: String? { description }
}

struct VehicleProfile: Codable, Equatable, Sendable {
    static let modelYearRange: ClosedRange<Int> = 1900...2100

    let displayName: String
    let make: String
    let model: String
    let generation: String
    let modelYear: Int
    let engineCode: String
    let displacementLiters: Double
    let market: String?
    let trim: String?
    let vin: String?
    let source: VehicleProfileSource
    let updatedAt: Date

    init(
        displayName: String,
        make: String,
        model: String,
        generation: String,
        modelYear: Int,
        engineCode: String,
        displacementLiters: Double,
        market: String? = nil,
        trim: String? = nil,
        vin: String? = nil,
        source: VehicleProfileSource,
        updatedAt: Date
    ) {
        self.displayName = displayName
        self.make = make
        self.model = model
        self.generation = generation
        self.modelYear = modelYear
        self.engineCode = engineCode
        self.displacementLiters = displacementLiters
        self.market = market
        self.trim = trim
        self.vin = vin
        self.source = source
        self.updatedAt = updatedAt
    }

    func validate() throws {
        try Self.requireNonEmpty(displayName, error: .emptyDisplayName)
        try Self.requireNonEmpty(make, error: .emptyMake)
        try Self.requireNonEmpty(model, error: .emptyModel)
        try Self.requireNonEmpty(generation, error: .emptyGeneration)
        try Self.requireNonEmpty(engineCode, error: .emptyEngineCode)

        if let market {
            try Self.requireNonEmpty(market, error: .emptyMarket)
        }
        if let trim {
            try Self.requireNonEmpty(trim, error: .emptyTrim)
        }
        if let vin, !Self.isValidVIN(vin) {
            throw VehicleProfileValidationError.invalidVIN
        }

        guard Self.modelYearRange.contains(modelYear) else {
            throw VehicleProfileValidationError.modelYearOutOfRange(modelYear)
        }
        guard displacementLiters.isFinite, displacementLiters > 0 else {
            throw VehicleProfileValidationError.invalidDisplacement(displacementLiters)
        }
    }

    private static let allowedVINCharacters = CharacterSet(
        charactersIn: "0123456789ABCDEFGHJKLMNPRSTUVWXYZ"
    )

    private static func requireNonEmpty(
        _ value: String,
        error: VehicleProfileValidationError
    ) throws {
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw error
        }
    }

    private static func isValidVIN(_ value: String) -> Bool {
        let scalars = value.unicodeScalars
        guard scalars.count == 17 else { return false }
        return scalars.allSatisfy { scalar in
            scalar.value <= 0x7F && allowedVINCharacters.contains(scalar)
        }
    }
}
```

### CamryDiag/Application/VehicleProfileUseCase.swift

**SHA-256:** `4d56cadcda284ac7d23b80eff9624fb39d60e01833825cea664865b60790cee1`

```swift
import Foundation

protocol VehicleProfileUseCaseProtocol: Sendable {
    func load() throws -> VehicleProfile?
    func save(_ profile: VehicleProfile) throws
}

struct VehicleProfileUseCase: VehicleProfileUseCaseProtocol {
    private let store: VehicleProfileStoring

    init(store: VehicleProfileStoring) {
        self.store = store
    }

    func load() throws -> VehicleProfile? {
        try store.load()
    }

    func save(_ profile: VehicleProfile) throws {
        try store.save(profile)
    }
}
```

### CamryDiag/Application/VehicleProfileStorage.swift

**SHA-256:** `7de8d5ead8eac9d5464f93fcaa0eb0a34731216f93f9924d74e27ed60317514f`

```swift
import Foundation

protocol VehicleProfileStoring: Sendable {
    func load() throws -> VehicleProfile?
    func save(_ profile: VehicleProfile) throws
}
```

### CamryDiag/Persistence/JSONVehicleProfileStore.swift

**SHA-256:** `9b8b9f400c57bbb7a990e6e8ef541489a083ba848f27edf5cf43842d4f583a74`

```swift
import Foundation

protocol VehicleProfileFileWriting: Sendable {
    func write(_ data: Data, to url: URL) throws
}

struct AtomicVehicleProfileFileWriter: VehicleProfileFileWriting {
    func write(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
    }
}

enum VehicleProfileStoreError: Error, LocalizedError, Equatable, Sendable {
    case directoryUnavailable
    case readFailed
    case writeFailed
    case corruptedData
    case unsupportedSchemaVersion(Int)
    case encodingFailed
    case invalidProfile

    var errorDescription: String? {
        switch self {
        case .directoryUnavailable:
            return "Недоступен каталог хранения профиля автомобиля."
        case .readFailed:
            return "Не удалось прочитать профиль автомобиля."
        case .writeFailed:
            return "Не удалось сохранить профиль автомобиля."
        case .corruptedData:
            return "Файл профиля автомобиля повреждён или имеет неверный формат."
        case .unsupportedSchemaVersion(let version):
            return "Неподдерживаемая версия схемы профиля автомобиля: \(version)."
        case .encodingFailed:
            return "Не удалось закодировать профиль автомобиля."
        case .invalidProfile:
            return "Профиль автомобиля не прошёл проверку."
        }
    }
}

final class JSONVehicleProfileStore: VehicleProfileStoring, @unchecked Sendable {
    static let fileName = "vehicle-profile.json"
    static let currentSchemaVersion = 1

    private struct SchemaEnvelope: Decodable {
        let schemaVersion: Int
    }

    private struct StoredVehicleProfile: Codable {
        let schemaVersion: Int
        let profile: VehicleProfile
    }

    private let directory: URL
    private let fileManager: FileManager
    private let writer: VehicleProfileFileWriting
    private let lock = NSLock()

    init(
        directory: URL? = nil,
        fileManager: FileManager = .default,
        writer: VehicleProfileFileWriting = AtomicVehicleProfileFileWriter()
    ) {
        self.directory = directory ?? Self.defaultDirectory(fileManager: fileManager)
        self.fileManager = fileManager
        self.writer = writer
    }

    func load() throws -> VehicleProfile? {
        lock.lock()
        defer { lock.unlock() }

        let url = fileURL
        guard fileManager.fileExists(atPath: url.path) else {
            return nil
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw VehicleProfileStoreError.readFailed
        }

        let decoder = JSONDecoder()
        let envelope: SchemaEnvelope
        do {
            envelope = try decoder.decode(SchemaEnvelope.self, from: data)
        } catch {
            throw VehicleProfileStoreError.corruptedData
        }

        guard envelope.schemaVersion == Self.currentSchemaVersion else {
            throw VehicleProfileStoreError.unsupportedSchemaVersion(envelope.schemaVersion)
        }

        let stored: StoredVehicleProfile
        do {
            stored = try decoder.decode(StoredVehicleProfile.self, from: data)
        } catch {
            throw VehicleProfileStoreError.corruptedData
        }

        guard stored.schemaVersion == Self.currentSchemaVersion else {
            throw VehicleProfileStoreError.unsupportedSchemaVersion(stored.schemaVersion)
        }

        do {
            try stored.profile.validate()
        } catch {
            throw VehicleProfileStoreError.corruptedData
        }

        return stored.profile
    }

    func save(_ profile: VehicleProfile) throws {
        do {
            try profile.validate()
        } catch {
            throw VehicleProfileStoreError.invalidProfile
        }

        lock.lock()
        defer { lock.unlock() }

        let stored = StoredVehicleProfile(
            schemaVersion: Self.currentSchemaVersion,
            profile: profile
        )
        let data: Data
        do {
            data = try Self.makeEncoder().encode(stored)
        } catch {
            throw VehicleProfileStoreError.encodingFailed
        }

        try ensureDirectory()
        do {
            try writer.write(data, to: fileURL)
        } catch {
            throw VehicleProfileStoreError.writeFailed
        }
    }

    private func ensureDirectory() throws {
        if !fileManager.fileExists(atPath: directory.path) {
            do {
                try fileManager.createDirectory(
                    at: directory,
                    withIntermediateDirectories: true
                )
            } catch {
                throw VehicleProfileStoreError.directoryUnavailable
            }
        }

        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw VehicleProfileStoreError.directoryUnavailable
        }
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private static func defaultDirectory(fileManager: FileManager) -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent("CamryDiag/VehicleProfile", isDirectory: true)
    }

    private var fileURL: URL {
        directory.appendingPathComponent(Self.fileName, isDirectory: false)
    }
}
```

### project.yml

**SHA-256:** `f7f1298f5cc437a7cfa30bd0153933e9d77c94eb976b3004711a41baee3a9952`

```yaml
name: CamryDiag
options:
  createIntermediateGroups: true
  groupSortPosition: top

configs:
  Debug: debug
  Release: release

settings:
  base:
    IPHONEOS_DEPLOYMENT_TARGET: 16.0
    SWIFT_VERSION: 5.0
    SWIFT_STRICT_CONCURRENCY: minimal
    TARGETED_DEVICE_FAMILY: 1
    CODE_SIGNING_ALLOWED: NO
    DEVELOPMENT_TEAM: $(CAMRYDIAG_DEVELOPMENT_TEAM)
  configs:
    Debug:
      ENABLE_TESTABILITY: YES
      SWIFT_OPTIMIZATION_LEVEL: "-Onone"
    Release:
      SWIFT_OPTIMIZATION_LEVEL: "-O"

schemes:
  CamryDiag:
    build:
      targets:
        CamryDiag: all
        CamryDiagTests: test
    test:
      targets:
        - CamryDiagTests

  CamryDiagDevice:
    build:
      targets:
        CamryDiag: all

targets:
  CamryDiag:
    type: application
    platform: iOS
    deploymentTarget: 16.0
    sources:
      - path: CamryDiag
        excludes:
          - Info.plist
          - Core/OBD/OBDParserFixtures.swift
    settings:
      base:
        PRODUCT_NAME: CamryDiag
        PRODUCT_BUNDLE_IDENTIFIER: $(CAMRYDIAG_BUNDLE_IDENTIFIER)
        INFOPLIST_FILE: CamryDiag/Info.plist

  CamryDiagTests:
    type: bundle.unit-test
    platform: iOS
    deploymentTarget: 16.0
    sources:
      - path: CamryDiagTests
      - path: CamryDiag/Core/OBD/OBDParserFixtures.swift
    dependencies:
      - target: CamryDiag
    settings:
      base:
        PRODUCT_NAME: CamryDiagTests
        PRODUCT_BUNDLE_IDENTIFIER: $(CAMRYDIAG_BUNDLE_IDENTIFIER).tests
        ENABLE_TESTABILITY: YES
```

## 4. Tests and CI inventory

### 4.1 Full test files

#### CamryDiagTests/VehicleProfileEditorTests.swift

**SHA-256:** `ca5c4918f03560c0e60da97c0ca21b42f98acbfefbc37563070a88421abe0ade`

```swift
import Foundation
import XCTest
@testable import CamryDiag

private final class FakeEditorProfileStore: VehicleProfileStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storedProfile: VehicleProfile?
    private var savedProfile: VehicleProfile?
    private var saveError: Error?
    private var saveCalls = 0

    func setStoredProfile(_ profile: VehicleProfile?) {
        lock.lock()
        storedProfile = profile
        lock.unlock()
    }

    func setSaveError(_ error: Error?) {
        lock.lock()
        saveError = error
        lock.unlock()
    }

    func currentSavedProfile() -> VehicleProfile? {
        lock.lock()
        defer { lock.unlock() }
        return savedProfile
    }

    func saveCallCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return saveCalls
    }

    func load() throws -> VehicleProfile? {
        lock.lock()
        defer { lock.unlock() }
        return storedProfile
    }

    func save(_ profile: VehicleProfile) throws {
        lock.lock()
        defer { lock.unlock() }
        saveCalls += 1
        if let saveError {
            throw saveError
        }
        savedProfile = profile
    }
}

@MainActor
final class VehicleProfileEditorTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    func testOpeningEditorFromEmptyState() {
        let (viewModel, _) = makeEmptyViewModel()

        viewModel.presentCreateEditor()

        XCTAssertTrue(viewModel.isEditorPresented)
        XCTAssertEqual(viewModel.editorDraft, VehicleProfileDraft())
        XCTAssertTrue(viewModel.editorFieldErrors.isEmpty)
        XCTAssertNil(viewModel.saveError)
    }

    func testSuccessfulCreationPersistsProfileAndClosesEditor() {
        let (viewModel, store) = makeEmptyViewModel()
        let expected = makeExpectedProfile()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()

        XCTAssertTrue(viewModel.saveEditorDraft())
        XCTAssertFalse(viewModel.isEditorPresented)
        XCTAssertEqual(store.currentSavedProfile(), expected)
        XCTAssertEqual(store.saveCallCount(), 1)
        XCTAssertNil(viewModel.saveError)
        XCTAssertTrue(viewModel.editorFieldErrors.isEmpty)
    }

    func testCreationUsesUserConfirmedSource() {
        let (viewModel, store) = makeEmptyViewModel()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()
        XCTAssertTrue(viewModel.saveEditorDraft())

        XCTAssertEqual(store.currentSavedProfile()?.source, VehicleProfileSource.userConfirmed)
    }

    func testCreationUsesInjectedUpdatedAt() {
        let (viewModel, store) = makeEmptyViewModel()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()
        XCTAssertTrue(viewModel.saveEditorDraft())

        XCTAssertEqual(store.currentSavedProfile()?.updatedAt, fixedDate)
    }

    func testSuccessfulCreationPublishesLoadedState() {
        let (viewModel, _) = makeEmptyViewModel()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()
        XCTAssertTrue(viewModel.saveEditorDraft())

        XCTAssertEqual(viewModel.state, .loaded(makeExpectedProfile()))
    }

    func testSuccessfulCreationPublishesProfileForMainCard() {
        let (viewModel, _) = makeEmptyViewModel()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()
        XCTAssertTrue(viewModel.saveEditorDraft())

        guard case .loaded(let profile) = viewModel.state else {
            return XCTFail("Expected loaded profile state")
        }
        XCTAssertEqual(profile.displayName, "Toyota Camry XV50")
        XCTAssertEqual(profile.make, "Toyota")
        XCTAssertEqual(profile.model, "Camry")
        XCTAssertEqual(profile.generation, "XV50")
    }

    func testRequiredFieldValidationErrorsAreMappedToFields() {
        let cases: [(VehicleProfileDraftField, (inout VehicleProfileDraft) -> Void)] = [
            (.displayName, { $0.displayName = " \n" }),
            (.make, { $0.make = "" }),
            (.model, { $0.model = "\t" }),
            (.generation, { $0.generation = "  " }),
            (.engineCode, { $0.engineCode = "\n" })
        ]

        for (field, mutate) in cases {
            let (viewModel, store) = makeEmptyViewModel()
            var draft = makeValidDraft()
            mutate(&draft)
            viewModel.presentCreateEditor()
            viewModel.editorDraft = draft

            XCTAssertFalse(viewModel.saveEditorDraft())
            XCTAssertNotNil(viewModel.editorError(for: field))
            XCTAssertTrue(viewModel.isEditorPresented)
            XCTAssertEqual(viewModel.state, .empty)
            XCTAssertEqual(store.saveCallCount(), 0)
        }
    }

    func testInvalidModelYearMapsToModelYearField() {
        for yearText in ["abc", "2013.0", "1899", "2101"] {
            let (viewModel, store) = makeEmptyViewModel()
            viewModel.presentCreateEditor()
            viewModel.editorDraft = makeValidDraft()
            viewModel.editorDraft.modelYearText = yearText

            XCTAssertFalse(viewModel.saveEditorDraft())
            XCTAssertNotNil(viewModel.editorError(for: .modelYear))
            XCTAssertTrue(viewModel.isEditorPresented)
            XCTAssertEqual(store.saveCallCount(), 0)
        }
    }

    func testInvalidDisplacementMapsToDisplacementField() {
        for displacementText in ["abc", "0", "-1"] {
            let (viewModel, store) = makeEmptyViewModel()
            viewModel.presentCreateEditor()
            viewModel.editorDraft = makeValidDraft()
            viewModel.editorDraft.displacementText = displacementText

            XCTAssertFalse(viewModel.saveEditorDraft())
            XCTAssertNotNil(viewModel.editorError(for: .displacementLiters))
            XCTAssertTrue(viewModel.isEditorPresented)
            XCTAssertEqual(store.saveCallCount(), 0)
        }
    }

    func testInvalidVINMapsToVINField() {
        for vin in [
            "1HGCM82633A00435",
            "1HGCM82633A00435I",
            "1HGCM82633A0043\u{017F}"
        ] {
            let (viewModel, store) = makeEmptyViewModel()
            viewModel.presentCreateEditor()
            viewModel.editorDraft = makeValidDraft()
            viewModel.editorDraft.vin = vin

            XCTAssertFalse(viewModel.saveEditorDraft())
            XCTAssertNotNil(viewModel.editorError(for: .vin))
            XCTAssertTrue(viewModel.isEditorPresented)
            XCTAssertEqual(store.saveCallCount(), 0)
        }
    }

    func testDisplacementCommaIsSupportedWhenCreating() {
        let (viewModel, store) = makeEmptyViewModel()

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()
        viewModel.editorDraft.displacementText = "2,5"

        XCTAssertTrue(viewModel.saveEditorDraft())
        XCTAssertEqual(store.currentSavedProfile()?.displacementLiters, 2.5)
        XCTAssertEqual(viewModel.state, .loaded(makeExpectedProfile(displacementLiters: 2.5)))
    }

    func testInvalidDraftDoesNotCallSaveOrStorage() {
        let (viewModel, store) = makeEmptyViewModel()
        var draft = makeValidDraft()
        draft.displayName = " "
        viewModel.presentCreateEditor()
        viewModel.editorDraft = draft

        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 0)
        XCTAssertNil(store.currentSavedProfile())
        XCTAssertEqual(viewModel.state, .empty)
        XCTAssertTrue(viewModel.isEditorPresented)
        XCTAssertEqual(viewModel.editorDraft, draft)
    }

    func testStorageErrorPreservesFormAndEmptyState() throws {
        let (viewModel, store) = makeEmptyViewModel()
        let draft = makeValidDraft()
        store.setSaveError(VehicleProfileStoreError.writeFailed)
        viewModel.presentCreateEditor()
        viewModel.editorDraft = draft

        XCTAssertFalse(viewModel.saveEditorDraft())

        let message = try XCTUnwrap(VehicleProfileStoreError.writeFailed.errorDescription)
        XCTAssertTrue(viewModel.isEditorPresented)
        XCTAssertEqual(viewModel.editorDraft, draft)
        XCTAssertEqual(viewModel.state, .empty)
        XCTAssertEqual(viewModel.saveError, message)
        XCTAssertNil(store.currentSavedProfile())
        XCTAssertEqual(store.saveCallCount(), 1)
    }

    func testSaveCanBeRetriedAfterStorageError() {
        let (viewModel, store) = makeEmptyViewModel()
        store.setSaveError(VehicleProfileStoreError.writeFailed)
        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()

        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 1)

        store.setSaveError(nil)

        XCTAssertTrue(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 2)
        XCTAssertEqual(store.currentSavedProfile(), makeExpectedProfile())
        XCTAssertEqual(viewModel.state, .loaded(makeExpectedProfile()))
        XCTAssertFalse(viewModel.isEditorPresented)
        XCTAssertNil(viewModel.saveError)
    }

    func testSaveEditorDraftIsRejectedWhenStateIsLoaded() {
        let existingProfile = makeExpectedProfile()
        let (viewModel, store) = makeLoadedViewModel(profile: existingProfile)
        viewModel.editorDraft = makeValidDraft()
        viewModel.isEditorPresented = true

        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 0)
        XCTAssertEqual(viewModel.state, .loaded(existingProfile))
    }

    func testSaveEditorDraftIsRejectedWhenEditorIsClosed() {
        let (viewModel, store) = makeEmptyViewModel()
        viewModel.editorDraft = makeValidDraft()

        XCTAssertFalse(viewModel.isEditorPresented)
        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 0)
        XCTAssertEqual(viewModel.state, .empty)
        XCTAssertNil(store.currentSavedProfile())
    }

    func testRejectedLoadedSaveDoesNotReplaceExistingProfile() {
        let existingProfile = makeExpectedProfile()
        let (viewModel, store) = makeLoadedViewModel(profile: existingProfile)
        viewModel.editorDraft = makeValidDraft()
        viewModel.isEditorPresented = true

        XCTAssertFalse(viewModel.saveEditorDraft())

        guard case .loaded(let profile) = viewModel.state else {
            return XCTFail("Expected loaded profile state")
        }
        let storedProfile = try? store.load()
        XCTAssertEqual(profile, existingProfile)
        XCTAssertEqual(storedProfile, existingProfile)
        XCTAssertEqual(store.saveCallCount(), 0)
    }

    private func makeEmptyViewModel() -> (VehicleProfileViewModel, FakeEditorProfileStore) {
        let store = FakeEditorProfileStore()
        let date = fixedDate
        let viewModel = VehicleProfileViewModel(
            useCase: VehicleProfileUseCase(store: store),
            now: { date }
        )
        viewModel.loadIfNeeded()
        XCTAssertEqual(viewModel.state, .empty)
        return (viewModel, store)
    }

    private func makeLoadedViewModel(
        profile: VehicleProfile
    ) -> (VehicleProfileViewModel, FakeEditorProfileStore) {
        let store = FakeEditorProfileStore()
        store.setStoredProfile(profile)
        let date = fixedDate
        let viewModel = VehicleProfileViewModel(
            useCase: VehicleProfileUseCase(store: store),
            now: { date }
        )
        viewModel.loadIfNeeded()
        XCTAssertEqual(viewModel.state, .loaded(profile))
        return (viewModel, store)
    }

    private func makeValidDraft() -> VehicleProfileDraft {
        var draft = VehicleProfileDraft()
        draft.displayName = "Toyota Camry XV50"
        draft.make = "Toyota"
        draft.model = "Camry"
        draft.generation = "XV50"
        draft.modelYearText = "2013"
        draft.engineCode = "1AZ-FE"
        draft.displacementText = "2.0"
        return draft
    }

    private func makeExpectedProfile(
        displacementLiters: Double = 2.0
    ) -> VehicleProfile {
        VehicleProfile(
            displayName: "Toyota Camry XV50",
            make: "Toyota",
            model: "Camry",
            generation: "XV50",
            modelYear: 2013,
            engineCode: "1AZ-FE",
            displacementLiters: displacementLiters,
            market: nil,
            trim: nil,
            vin: nil,
            source: .userConfirmed,
            updatedAt: fixedDate
        )
    }
}
```

#### CamryDiagTests/VehicleProfileDraftTests.swift

**SHA-256:** `64e2821091b070bddc108d8e9e8715d68dd369ab2d520934009544d71a4ab939`

```swift
import Foundation
import XCTest
@testable import CamryDiag

final class VehicleProfileDraftTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    func testEmptyDraftHasEmptyFields() {
        let draft = VehicleProfileDraft()

        XCTAssertEqual(draft.displayName, "")
        XCTAssertEqual(draft.make, "")
        XCTAssertEqual(draft.model, "")
        XCTAssertEqual(draft.generation, "")
        XCTAssertEqual(draft.modelYearText, "")
        XCTAssertEqual(draft.engineCode, "")
        XCTAssertEqual(draft.displacementText, "")
        XCTAssertEqual(draft.market, "")
        XCTAssertEqual(draft.trim, "")
        XCTAssertEqual(draft.vin, "")
    }

    func testDraftInitializedFromProfileCopiesFields() {
        let profile = makeProfile()

        let draft = VehicleProfileDraft(profile: profile)

        XCTAssertEqual(draft.displayName, profile.displayName)
        XCTAssertEqual(draft.make, profile.make)
        XCTAssertEqual(draft.model, profile.model)
        XCTAssertEqual(draft.generation, profile.generation)
        XCTAssertEqual(draft.modelYearText, "2013")
        XCTAssertEqual(draft.engineCode, profile.engineCode)
        XCTAssertEqual(draft.displacementText, "2.5")
        XCTAssertEqual(draft.market, "Россия")
        XCTAssertEqual(draft.trim, "Comfort")
        XCTAssertEqual(draft.vin, "1HGCM82633A004352")
    }

    func testNilOptionalFieldsInitializeAsEmptyStrings() {
        let profile = makeProfile(market: nil, trim: nil, vin: nil)

        let draft = VehicleProfileDraft(profile: profile)

        XCTAssertEqual(draft.market, "")
        XCTAssertEqual(draft.trim, "")
        XCTAssertEqual(draft.vin, "")
    }

    func testRequiredFieldsAreTrimmedWhenBuildingProfile() throws {
        var draft = makeValidDraft()
        draft.displayName = "  Toyota Camry XV50 \n"
        draft.make = " Toyota "
        draft.model = "\tCamry "
        draft.generation = " XV50\n"
        draft.engineCode = " 1AZ-FE "

        let profile = try draft.makeProfile(updatedAt: fixedDate)

        XCTAssertEqual(profile.displayName, "Toyota Camry XV50")
        XCTAssertEqual(profile.make, "Toyota")
        XCTAssertEqual(profile.model, "Camry")
        XCTAssertEqual(profile.generation, "XV50")
        XCTAssertEqual(profile.engineCode, "1AZ-FE")
    }

    func testEmptyRequiredFieldsMapToTheirFields() {
        let cases: [(VehicleProfileDraftField, VehicleProfileValidationError, (inout VehicleProfileDraft) -> Void)] = [
            (.displayName, .emptyDisplayName, { $0.displayName = " \n" }),
            (.make, .emptyMake, { $0.make = "" }),
            (.model, .emptyModel, { $0.model = "\t" }),
            (.generation, .emptyGeneration, { $0.generation = "  " }),
            (.engineCode, .emptyEngineCode, { $0.engineCode = "\n" })
        ]

        for (field, domainError, mutate) in cases {
            var draft = makeValidDraft()
            mutate(&draft)

            assertDraftError(
                draft,
                equals: .validation(field: field, error: domainError)
            )
        }
    }

    func testEmptyOptionalFieldsBecomeNil() throws {
        var draft = makeValidDraft()
        draft.market = "  "
        draft.trim = "\n"

        let profile = try draft.makeProfile(updatedAt: fixedDate)

        XCTAssertNil(profile.market)
        XCTAssertNil(profile.trim)
    }

    func testOptionalFieldsAreTrimmed() throws {
        var draft = makeValidDraft()
        draft.market = " Россия "
        draft.trim = "\tComfort\n"

        let profile = try draft.makeProfile(updatedAt: fixedDate)

        XCTAssertEqual(profile.market, "Россия")
        XCTAssertEqual(profile.trim, "Comfort")
    }

    func testVINHandlesEmptyAndNonASCIIInput() throws {
        var emptyDraft = makeValidDraft()
        emptyDraft.vin = " \n"

        let profile = try emptyDraft.makeProfile(updatedAt: fixedDate)

        XCTAssertNil(profile.vin)

        for vin in [
            "1HGCM82633A00435\u{017F}",
            "1HGCM82633A0043\u{FB05}"
        ] {
            var invalidDraft = makeValidDraft()
            invalidDraft.vin = vin

            assertDraftError(
                invalidDraft,
                equals: .validation(field: .vin, error: .invalidVIN)
            )
        }
    }

    func testValidVINIsNormalizedToUppercase() throws {
        let cases: [(String, String)] = [
            ("1hgcm82633a004352", "1HGCM82633A004352"),
            (" \n1hgcm82633a004352\t ", "1HGCM82633A004352")
        ]

        for (vin, expected) in cases {
            var draft = makeValidDraft()
            draft.vin = vin

            let profile = try draft.makeProfile(updatedAt: fixedDate)

            XCTAssertEqual(profile.vin, expected)
        }
    }

    func testInvalidVINLengthMapsToVINField() {
        for vin in ["1HGCM82633A00435", "1HGCM82633A0043522"] {
            var draft = makeValidDraft()
            draft.vin = vin

            assertDraftError(
                draft,
                equals: .validation(field: .vin, error: .invalidVIN)
            )
        }
    }

    func testInvalidVINCharactersMapToVINField() {
        for vin in [
            "1HGCM82633A00435I",
            "1HGCM82633A00435O",
            "1HGCM82633A00435Q",
            "1HGCM82633A00435-",
            "1HGCM82633A00435Я"
        ] {
            var draft = makeValidDraft()
            draft.vin = vin

            assertDraftError(
                draft,
                equals: .validation(field: .vin, error: .invalidVIN)
            )
        }
    }

    func testValidModelYearAndBoundariesAreAccepted() throws {
        let cases: [(String, Int)] = [
            ("1900", 1900),
            (" 2013 ", 2013),
            ("2100\n", 2100)
        ]

        for (text, expected) in cases {
            var draft = makeValidDraft()
            draft.modelYearText = text

            let profile = try draft.makeProfile(updatedAt: fixedDate)

            XCTAssertEqual(profile.modelYear, expected)
        }
    }

    func testNonNumericModelYearMapsToModelYearField() {
        for yearText in ["", "2013.0", "abc"] {
            var draft = makeValidDraft()
            draft.modelYearText = yearText

            assertDraftError(draft, equals: .invalidModelYear)
        }
    }

    func testOutOfRangeModelYearMapsToModelYearField() {
        for year in [1899, 2101] {
            var draft = makeValidDraft()
            draft.modelYearText = String(year)

            assertDraftError(
                draft,
                equals: .validation(
                    field: .modelYear,
                    error: .modelYearOutOfRange(year)
                )
            )
        }
    }

    func testDisplacementAcceptsDotAndComma() throws {
        let cases: [(String, Double)] = [
            ("2.0", 2.0),
            ("2,5", 2.5),
            (" 2,5 ", 2.5),
            ("2", 2.0),
            ("\t2.0\n", 2.0)
        ]

        for (text, expected) in cases {
            var draft = makeValidDraft()
            draft.displacementText = text

            let profile = try draft.makeProfile(updatedAt: fixedDate)

            XCTAssertEqual(profile.displacementLiters, expected, accuracy: 0.0001)
        }
    }

    func testZeroAndNegativeDisplacementMapToDisplacementField() {
        for value in [0.0, -1.0, -0.1] {
            var draft = makeValidDraft()
            draft.displacementText = String(value)

            assertDraftError(
                draft,
                equals: .validation(
                    field: .displacementLiters,
                    error: .invalidDisplacement(value)
                )
            )
        }
    }

    func testNonFiniteDisplacementIsRejected() {
        let infinityCases: [(String, Double)] = [
            ("inf", Double.infinity),
            ("infinity", Double.infinity),
            ("-inf", -Double.infinity)
        ]

        for (text, value) in infinityCases {
            var draft = makeValidDraft()
            draft.displacementText = text

            assertDraftError(
                draft,
                equals: .validation(
                    field: .displacementLiters,
                    error: .invalidDisplacement(value)
                )
            )
        }

        var nanDraft = makeValidDraft()
        nanDraft.displacementText = "nan"

        XCTAssertThrowsError(try nanDraft.makeProfile(updatedAt: fixedDate)) { error in
            guard let draftError = error as? VehicleProfileDraftError else {
                return XCTFail("Unexpected error type: \(error)")
            }

            XCTAssertEqual(draftError.field, .displacementLiters)
            XCTAssertNotNil(draftError.errorDescription)

            guard case .validation(_, let domainError) = draftError else {
                return XCTFail("Unexpected error: \(draftError)")
            }

            guard case .invalidDisplacement(let value) = domainError else {
                return XCTFail("Unexpected domain error: \(domainError)")
            }

            XCTAssertTrue(value.isNaN)
        }
    }

    func testNonNumericDisplacementMapsToDisplacementField() {
        for text in ["", "abc", "1.2.3"] {
            var draft = makeValidDraft()
            draft.displacementText = text

            assertDraftError(draft, equals: .invalidDisplacement)
        }
    }

    func testCreateUsesUserConfirmedSource() throws {
        let profile = try makeValidDraft().makeProfile(updatedAt: fixedDate)

        XCTAssertEqual(profile.source, .userConfirmed)
    }

    func testEditPreservesSource() throws {
        for source in [VehicleProfileSource.adapterRead, .imported] {
            let draft = VehicleProfileDraft(profile: makeProfile(source: source))

            let profile = try draft.makeProfile(updatedAt: fixedDate)

            XCTAssertEqual(profile.source, source)
        }
    }

    func testUpdatedAtIsPassedThroughDeterministically() throws {
        let profile = try makeValidDraft().makeProfile(updatedAt: fixedDate)

        XCTAssertEqual(profile.updatedAt, fixedDate)
    }

    private func makeValidDraft() -> VehicleProfileDraft {
        var draft = VehicleProfileDraft()
        draft.displayName = "Toyota Camry XV50"
        draft.make = "Toyota"
        draft.model = "Camry"
        draft.generation = "XV50"
        draft.modelYearText = "2013"
        draft.engineCode = "1AZ-FE"
        draft.displacementText = "2.0"
        return draft
    }

    private func makeProfile(
        source: VehicleProfileSource = .userConfirmed,
        market: String? = "Россия",
        trim: String? = "Comfort",
        vin: String? = "1HGCM82633A004352"
    ) -> VehicleProfile {
        VehicleProfile(
            displayName: "Toyota Camry XV50",
            make: "Toyota",
            model: "Camry",
            generation: "XV50",
            modelYear: 2013,
            engineCode: "1AZ-FE",
            displacementLiters: 2.5,
            market: market,
            trim: trim,
            vin: vin,
            source: source,
            updatedAt: fixedDate
        )
    }

    private func assertDraftError(
        _ draft: VehicleProfileDraft,
        equals expected: VehicleProfileDraftError,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(
            try draft.makeProfile(updatedAt: fixedDate),
            file: file,
            line: line
        ) { error in
            guard let draftError = error as? VehicleProfileDraftError else {
                return XCTFail(
                    "Unexpected error type: \(error)",
                    file: file,
                    line: line
                )
            }

            XCTAssertEqual(draftError, expected, file: file, line: line)
            XCTAssertNotNil(draftError.errorDescription, file: file, line: line)
        }
    }
}
```

#### CamryDiagTests/VehicleProfileViewModelTests.swift

**SHA-256:** `94a41c84c0375453f56251db6bdc5eb3061f53f217a9002da6ca72d9d5020a41`

```swift
import Foundation
import XCTest
@testable import CamryDiag

private final class FakeVehicleProfileStore: VehicleProfileStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storedProfile: VehicleProfile?
    private var savedProfile: VehicleProfile?
    private var loadError: Error?
    private var saveError: Error?
    private var loadCalls = 0

    func setStoredProfile(_ profile: VehicleProfile?) {
        lock.lock()
        storedProfile = profile
        lock.unlock()
    }

    func setLoadError(_ error: Error?) {
        lock.lock()
        loadError = error
        lock.unlock()
    }

    func setSaveError(_ error: Error?) {
        lock.lock()
        saveError = error
        lock.unlock()
    }

    func currentSavedProfile() -> VehicleProfile? {
        lock.lock()
        defer { lock.unlock() }
        return savedProfile
    }

    func loadCallCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return loadCalls
    }

    func load() throws -> VehicleProfile? {
        lock.lock()
        defer { lock.unlock() }
        loadCalls += 1
        if let loadError {
            throw loadError
        }
        return storedProfile
    }

    func save(_ profile: VehicleProfile) throws {
        lock.lock()
        defer { lock.unlock() }
        if let saveError {
            throw saveError
        }
        savedProfile = profile
    }
}

@MainActor
final class VehicleProfileViewModelTests: XCTestCase {
    func testInitialStateIsLoading() {
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: FakeVehicleProfileStore()))

        XCTAssertEqual(viewModel.state, .loading)
        XCTAssertNil(viewModel.saveError)
    }

    func testMissingProfileLoadsAsEmpty() {
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: FakeVehicleProfileStore()))

        viewModel.loadIfNeeded()

        XCTAssertEqual(viewModel.state, .empty)
    }

    func testStoredProfileLoadsAsLoaded() {
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        store.setStoredProfile(profile)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))

        viewModel.loadIfNeeded()

        XCTAssertEqual(viewModel.state, .loaded(profile))
    }

    func testLoadErrorLoadsAsFailedWithMessage() throws {
        let errors: [VehicleProfileStoreError] = [
            .corruptedData,
            .unsupportedSchemaVersion(99)
        ]

        for error in errors {
            let store = FakeVehicleProfileStore()
            store.setLoadError(error)
            let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))

            viewModel.loadIfNeeded()

            let message = try XCTUnwrap(error.errorDescription)
            XCTAssertEqual(viewModel.state, .failed(message))
        }
    }

    func testLoadIfNeededLoadsOnlyOnce() {
        let store = FakeVehicleProfileStore()
        store.setStoredProfile(makeProfile())
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))

        viewModel.loadIfNeeded()
        viewModel.loadIfNeeded()

        XCTAssertEqual(store.loadCallCount(), 1)
        XCTAssertEqual(viewModel.state, .loaded(makeProfile()))
    }

    func testReloadRecoversAfterFailure() throws {
        let store = FakeVehicleProfileStore()
        store.setLoadError(VehicleProfileStoreError.readFailed)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()

        let failureMessage = try XCTUnwrap(VehicleProfileStoreError.readFailed.errorDescription)
        XCTAssertEqual(viewModel.state, .failed(failureMessage))

        let profile = makeProfile()
        store.setLoadError(nil)
        store.setStoredProfile(profile)
        viewModel.reload()

        XCTAssertEqual(store.loadCallCount(), 2)
        XCTAssertEqual(viewModel.state, .loaded(profile))
    }

    func testReloadAfterSuccessfulLoadRefreshesState() {
        let store = FakeVehicleProfileStore()
        let original = makeProfile()
        store.setStoredProfile(original)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()
        XCTAssertEqual(viewModel.state, .loaded(original))

        let updated = makeProfile(
            displayName: "Toyota Camry XV50 2.0",
            updatedAt: Date(timeIntervalSince1970: 1_700_000_100)
        )
        store.setStoredProfile(updated)
        viewModel.reload()

        XCTAssertEqual(store.loadCallCount(), 2)
        XCTAssertEqual(viewModel.state, .loaded(updated))
        XCTAssertNil(viewModel.saveError)
    }

    func testSaveFromEmptyPublishesLoadedProfile() {
        let store = FakeVehicleProfileStore()
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()
        let profile = makeProfile()

        viewModel.save(profile)

        XCTAssertEqual(viewModel.state, .loaded(profile))
        XCTAssertEqual(store.currentSavedProfile(), profile)
        XCTAssertNil(viewModel.saveError)
    }

    func testSaveFromFailedPublishesLoadedProfile() throws {
        let store = FakeVehicleProfileStore()
        store.setLoadError(VehicleProfileStoreError.readFailed)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()

        let failureMessage = try XCTUnwrap(VehicleProfileStoreError.readFailed.errorDescription)
        XCTAssertEqual(viewModel.state, .failed(failureMessage))

        store.setLoadError(nil)
        let profile = makeProfile()
        viewModel.save(profile)

        XCTAssertEqual(viewModel.state, .loaded(profile))
        XCTAssertEqual(store.currentSavedProfile(), profile)
        XCTAssertNil(viewModel.saveError)
    }

    func testSaveUpdatesLoadedProfile() {
        let store = FakeVehicleProfileStore()
        let original = makeProfile(displayName: "Toyota Camry XV50")
        store.setStoredProfile(original)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()
        let updated = makeProfile(
            displayName: "Toyota Camry XV50 2.0",
            updatedAt: Date(timeIntervalSince1970: 1_700_000_100)
        )

        viewModel.save(updated)

        XCTAssertEqual(viewModel.state, .loaded(updated))
        XCTAssertEqual(store.currentSavedProfile(), updated)
        XCTAssertNil(viewModel.saveError)
    }

    func testSaveFailurePreservesStateAndPublishesError() throws {
        let store = FakeVehicleProfileStore()
        let original = makeProfile()
        store.setStoredProfile(original)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()

        store.setSaveError(VehicleProfileStoreError.writeFailed)
        viewModel.save(makeProfile(displayName: "Replacement"))

        let message = try XCTUnwrap(VehicleProfileStoreError.writeFailed.errorDescription)
        XCTAssertEqual(viewModel.state, .loaded(original))
        XCTAssertEqual(viewModel.saveError, message)
        XCTAssertNil(store.currentSavedProfile())

        store.setLoadError(VehicleProfileStoreError.readFailed)
        viewModel.reload()

        let loadMessage = try XCTUnwrap(VehicleProfileStoreError.readFailed.errorDescription)
        XCTAssertEqual(store.loadCallCount(), 2)
        XCTAssertEqual(viewModel.state, .failed(loadMessage))
        XCTAssertEqual(viewModel.saveError, message)

        store.setLoadError(nil)
        viewModel.reload()

        XCTAssertEqual(store.loadCallCount(), 3)
        XCTAssertEqual(viewModel.state, .loaded(original))
        XCTAssertNil(viewModel.saveError)
    }

    private func makeProfile(
        displayName: String = "Toyota Camry XV50",
        updatedAt: Date = Date(timeIntervalSince1970: 1_700_000_000)
    ) -> VehicleProfile {
        VehicleProfile(
            displayName: displayName,
            make: "Toyota",
            model: "Camry",
            generation: "XV50",
            modelYear: 2013,
            engineCode: "1AZ-FE",
            displacementLiters: 2.0,
            market: nil,
            trim: nil,
            vin: nil,
            source: .userConfirmed,
            updatedAt: updatedAt
        )
    }
}
```

#### CamryDiagTests/VehicleProfileModelTests.swift

**SHA-256:** `a63158bb9593206e8a202b5864868772e98e777ceef32f0124e351f988efc30b`

```swift
import XCTest
@testable import CamryDiag

final class VehicleProfileModelTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    func testValidProfilePassesValidation() throws {
        let profile = makeProfile(vin: "1HGCM82633A004352")

        try profile.validate()

        XCTAssertEqual(profile.displayName, "Toyota Camry XV50")
        XCTAssertEqual(profile.make, "Toyota")
        XCTAssertEqual(profile.model, "Camry")
        XCTAssertEqual(profile.generation, "XV50")
        XCTAssertEqual(profile.modelYear, 2013)
        XCTAssertEqual(profile.engineCode, "1AZ-FE")
        XCTAssertEqual(profile.displacementLiters, 2.0)
        XCTAssertEqual(profile.vin, "1HGCM82633A004352")
        XCTAssertEqual(profile.source, .userConfirmed)
        XCTAssertEqual(profile.updatedAt, fixedDate)
    }

    func testUnknownOptionalFieldsRemainNil() throws {
        let profile = makeProfile()

        try profile.validate()

        XCTAssertNil(profile.market)
        XCTAssertNil(profile.trim)
        XCTAssertNil(profile.vin)
    }

    func testEmptyRequiredStringFieldsAreRejected() {
        let cases: [(VehicleProfile, VehicleProfileValidationError)] = [
            (makeProfile(displayName: ""), .emptyDisplayName),
            (makeProfile(displayName: " \n"), .emptyDisplayName),
            (makeProfile(make: ""), .emptyMake),
            (makeProfile(model: "  "), .emptyModel),
            (makeProfile(generation: ""), .emptyGeneration),
            (makeProfile(engineCode: "\t"), .emptyEngineCode)
        ]

        for (profile, expectedError) in cases {
            assertValidationError(expectedError, for: profile)
        }
    }

    func testEmptyOptionalStringsAreRejected() {
        assertValidationError(.emptyMarket, for: makeProfile(market: ""))
        assertValidationError(.emptyTrim, for: makeProfile(trim: " \n"))
    }

    func testInvalidVINIsRejected() {
        let invalidVINs = [
            "",
            "1HGCM82633A00435",
            "1HGCM82633A0043522",
            "1HGCM82633A00435I",
            "1HGCM82633A00435O",
            "1HGCM82633A00435Q",
            "1hgcm82633a004352",
            "1HGCM82633A00435-",
            "1HGCM82633A00435Я"
        ]

        for vin in invalidVINs {
            assertValidationError(.invalidVIN, for: makeProfile(vin: vin))
        }
    }

    func testValidVINIsAccepted() throws {
        let profile = makeProfile(vin: "1HGCM82633A004352")

        try profile.validate()

        XCTAssertEqual(profile.vin, "1HGCM82633A004352")
    }

    func testInvalidModelYearIsRejected() {
        for year in [1899, 2101] {
            assertValidationError(
                .modelYearOutOfRange(year),
                for: makeProfile(modelYear: year)
            )
        }
    }

    func testModelYearBoundariesAreAccepted() throws {
        for year in [VehicleProfile.modelYearRange.lowerBound, VehicleProfile.modelYearRange.upperBound] {
            try makeProfile(modelYear: year).validate()
        }
    }

    func testInvalidDisplacementIsRejected() {
        for value in [0, -1.0, Double.infinity, -Double.infinity, Double.nan] {
            XCTAssertThrowsError(try makeProfile(displacementLiters: value).validate()) { error in
                guard let validationError = error as? VehicleProfileValidationError else {
                    return XCTFail("Unexpected error type: \(error)")
                }

                guard case .invalidDisplacement = validationError else {
                    return XCTFail("Expected invalidDisplacement, got \(validationError)")
                }
            }
        }
    }

    private func makeProfile(
        displayName: String = "Toyota Camry XV50",
        make: String = "Toyota",
        model: String = "Camry",
        generation: String = "XV50",
        modelYear: Int = 2013,
        engineCode: String = "1AZ-FE",
        displacementLiters: Double = 2.0,
        market: String? = nil,
        trim: String? = nil,
        vin: String? = nil,
        source: VehicleProfileSource = .userConfirmed
    ) -> VehicleProfile {
        VehicleProfile(
            displayName: displayName,
            make: make,
            model: model,
            generation: generation,
            modelYear: modelYear,
            engineCode: engineCode,
            displacementLiters: displacementLiters,
            market: market,
            trim: trim,
            vin: vin,
            source: source,
            updatedAt: fixedDate
        )
    }

    private func assertValidationError(
        _ expectedError: VehicleProfileValidationError,
        for profile: VehicleProfile,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(try profile.validate(), file: file, line: line) { error in
            guard let validationError = error as? VehicleProfileValidationError else {
                return XCTFail("Unexpected error type: \(error)", file: file, line: line)
            }

            XCTAssertEqual(validationError, expectedError, file: file, line: line)
        }
    }
}
```

#### CamryDiagTests/VehicleProfileStoreTests.swift

**SHA-256:** `574a05afc07379083baf745fe9152da2f3d7a22f9e0fc93709384d67abda02bf`

```swift
import XCTest
@testable import CamryDiag

private struct VehicleProfileTestEnvelope: Encodable {
    let schemaVersion: Int
    let profile: VehicleProfile
}

private struct FailingVehicleProfileWriter: VehicleProfileFileWriting {
    func write(_ data: Data, to url: URL) throws {
        throw VehicleProfileStoreError.writeFailed
    }
}

final class VehicleProfileStoreTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)
    private var directories: [URL] = []

    override func tearDown() {
        for directory in directories {
            try? FileManager.default.removeItem(at: directory)
        }
        directories.removeAll()
        super.tearDown()
    }

    func testRoundTripPreservesProfileAndOptionalFields() throws {
        let directory = try makeDirectory()
        let store = JSONVehicleProfileStore(directory: directory)
        let profile = makeProfile(
            market: "Россия",
            trim: "Comfort",
            vin: "1HGCM82633A004352"
        )

        try store.save(profile)
        let storedProfile = try store.load()
        let loaded = try XCTUnwrap(storedProfile)

        XCTAssertEqual(loaded, profile)
        XCTAssertEqual(loaded.market, "Россия")
        XCTAssertEqual(loaded.trim, "Comfort")
        XCTAssertEqual(loaded.vin, "1HGCM82633A004352")

        let data = try Data(contentsOf: fileURL(in: directory))
        let json = try JSONSerialization.jsonObject(with: data)
        let object = try XCTUnwrap(json as? [String: Any])
        let schemaVersion = try XCTUnwrap(object["schemaVersion"] as? Int)
        XCTAssertEqual(schemaVersion, JSONVehicleProfileStore.currentSchemaVersion)
    }

    func testOptionalFieldsRemainNilAfterRoundTrip() throws {
        let directory = try makeDirectory()
        let store = JSONVehicleProfileStore(directory: directory)
        let profile = makeProfile()

        try store.save(profile)
        let storedProfile = try store.load()
        let loaded = try XCTUnwrap(storedProfile)

        XCTAssertNil(loaded.market)
        XCTAssertNil(loaded.trim)
        XCTAssertNil(loaded.vin)
    }

    func testLoadMissingFileReturnsNil() throws {
        let directory = try makeDirectory()
        let store = JSONVehicleProfileStore(directory: directory)

        let loaded = try store.load()

        XCTAssertNil(loaded)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL(in: directory).path))
    }

    func testCorruptedJSONThrowsCorruptedData() throws {
        let directory = try makeDirectory()
        try Data("{not-valid-json".utf8).write(to: fileURL(in: directory))
        let store = JSONVehicleProfileStore(directory: directory)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(error as? VehicleProfileStoreError, .corruptedData)
        }
    }

    func testUnsupportedSchemaVersionIsRejected() throws {
        let directory = try makeDirectory()
        let envelope = VehicleProfileTestEnvelope(
            schemaVersion: 999,
            profile: makeProfile()
        )
        try JSONEncoder().encode(envelope).write(to: fileURL(in: directory))
        let store = JSONVehicleProfileStore(directory: directory)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(
                error as? VehicleProfileStoreError,
                .unsupportedSchemaVersion(999)
            )
        }
    }

    func testWriteFailureIsReported() throws {
        let directory = try makeDirectory()
        let store = JSONVehicleProfileStore(
            directory: directory,
            writer: FailingVehicleProfileWriter()
        )

        XCTAssertThrowsError(try store.save(makeProfile())) { error in
            XCTAssertEqual(error as? VehicleProfileStoreError, .writeFailed)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL(in: directory).path))
    }

    func testStoreUsesInjectedDirectory() throws {
        let directory = try makeDirectory()
        let unrelatedDirectory = try makeDirectory()
        let store = JSONVehicleProfileStore(directory: directory)
        let profile = makeProfile()

        try store.save(profile)

        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL(in: directory).path))
        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: fileURL(in: unrelatedDirectory).path
            )
        )
        let reloadedProfile = try JSONVehicleProfileStore(directory: directory).load()
        let reloaded = try XCTUnwrap(reloadedProfile)
        XCTAssertEqual(reloaded, profile)
    }

    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "CamryDiagVehicleProfileTests-\(UUID().uuidString)",
                isDirectory: true
            )
        try FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true
        )
        directories.append(url)
        return url
    }

    private func fileURL(in directory: URL) -> URL {
        directory.appendingPathComponent(JSONVehicleProfileStore.fileName)
    }

    private func makeProfile(
        market: String? = nil,
        trim: String? = nil,
        vin: String? = nil
    ) -> VehicleProfile {
        VehicleProfile(
            displayName: "Toyota Camry XV50",
            make: "Toyota",
            model: "Camry",
            generation: "XV50",
            modelYear: 2013,
            engineCode: "1AZ-FE",
            displacementLiters: 2.0,
            market: market,
            trim: trim,
            vin: vin,
            source: .userConfirmed,
            updatedAt: fixedDate
        )
    }
}
```

### 4.2 Full CI workflow

**SHA-256:** `e144297bc1ae9cfe55fb9db27f369557a2a5b6a14b1200d2f0b631436372b059`

```yaml
name: iOS build and test

on:
  workflow_dispatch:
  push:
    branches:
      - opencode/setup
  pull_request:
    branches:
      - main

permissions:
  contents: read

defaults:
  run:
    shell: bash

env:
  PROJECT_FILE: CamryDiag.xcodeproj
  SCHEME: CamryDiag
  DEVICE_SCHEME: CamryDiagDevice
  APP_TARGET: CamryDiag
  TEST_TARGET: CamryDiagTests
  DERIVED_DATA_PATH: DerivedData
  RESULT_BUNDLE: TestResults.xcresult
  XCODEGEN_VERSION: 2.49.0
  XCODEGEN_SHA256: ae5598b33a19ad1e23e775d6648f97375c3529c970905f489358a21055b65e53
  CI_BUNDLE_IDENTIFIER: ${{ vars.CAMRYDIAG_BUNDLE_IDENTIFIER }}
  REQUIRED_XCTEST_SUITES: OBDParserFixtureTests,ELMProtocolTests,ELM327ClientQueueTests,ELMEndpointValidatorTests,DiagnosticsUseCaseTests,DiagnosticsViewModelTests,DomainStateTests,DiagnosticReportBuilderTests,DiagnosticReportFormatterTests,ELMInitializationTests,PIDBitmapParserTests,PIDDiscoveryTests,OBDLiveDataDecoderTests,PIDAvailabilityTests,PIDMetadataTests,DTCParserTests,DTCServiceTests,FreezeFrameParserTests,FreezeFrameServiceTests,DiagnosticLogModelTests,DiagnosticLogStoreTests,DiagnosticLogExportTests,DiagnosticLoggingInstrumentationTests,VehicleProfileModelTests,VehicleProfileStoreTests,VehicleProfileUseCaseTests,AppContainerTests,VehicleProfileViewModelTests,VehicleProfileDraftTests,VehicleProfileEditorTests
  EXPECTED_XCTEST_COUNT: 392
  EXPECTED_XCTEST_SUITE_COUNTS: '{"OBDParserFixtureTests":7,"ELMProtocolTests":3,"ELM327ClientQueueTests":6,"ELMEndpointValidatorTests":3,"DiagnosticsUseCaseTests":11,"DiagnosticsViewModelTests":12,"DomainStateTests":4,"DiagnosticReportBuilderTests":32,"DiagnosticReportFormatterTests":9,"ELMInitializationTests":18,"PIDBitmapParserTests":11,"PIDDiscoveryTests":8,"OBDLiveDataDecoderTests":17,"PIDAvailabilityTests":10,"PIDMetadataTests":6,"DTCParserTests":22,"DTCServiceTests":14,"FreezeFrameParserTests":25,"FreezeFrameServiceTests":19,"DiagnosticLogModelTests":19,"DiagnosticLogStoreTests":41,"DiagnosticLogExportTests":9,"DiagnosticLoggingInstrumentationTests":13,"VehicleProfileModelTests":9,"VehicleProfileStoreTests":7,"VehicleProfileUseCaseTests":5,"AppContainerTests":3,"VehicleProfileViewModelTests":11,"VehicleProfileDraftTests":21,"VehicleProfileEditorTests":17}'

jobs:
  build-and-test:
    name: Build and XCTest on iOS Simulator
    runs-on: macos-15
    timeout-minutes: 30

    steps:
      - name: Check out repository
        uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262
        with:
          persist-credentials: false

      - name: Select Xcode 16.4
        uses: maxim-lobanov/setup-xcode@ed7a3b1fda3918c0306d1b724322adc0b8cc0a90
        with:
          xcode-version: '16.4'

      - name: Verify toolchain and simulator runtimes
        run: |
          set -euo pipefail
          xcodebuild -version
          xcode-select -p
          xcrun simctl list runtimes

      - name: Verify required inputs
        run: |
          set -euo pipefail
          for path in project.yml CamryDiag/Info.plist CamryDiagTests Scripts/check_dependency_direction.py; do
            if [ ! -e "$path" ]; then
              echo "::error::Missing required path: $path"
              exit 1
            fi
          done
          if [ -z "${CI_BUNDLE_IDENTIFIER}" ]; then
            echo "::error::Repository variable CAMRYDIAG_BUNDLE_IDENTIFIER is required for simulator builds."
            exit 1
          fi
          python3 - <<'PY'
          import os
          import re
          import sys

          value = os.environ["CI_BUNDLE_IDENTIFIER"]
          if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9-]*(\.[A-Za-z0-9][A-Za-z0-9-]*)+", value):
              print("::error::CAMRYDIAG_BUNDLE_IDENTIFIER must be a reverse-DNS bundle identifier.", file=sys.stderr)
              sys.exit(1)
          PY

      - name: Install pinned XcodeGen
        run: |
          set -euo pipefail
          archive="${RUNNER_TEMP}/xcodegen.zip"
          extract_dir="${RUNNER_TEMP}/xcodegen"
          install_prefix="/usr/local"

          curl -fsSL "https://github.com/yonaskolb/XcodeGen/releases/download/${XCODEGEN_VERSION}/xcodegen.zip" -o "${archive}"
          test -s "${archive}"
          echo "${XCODEGEN_SHA256}  ${archive}" | shasum -a 256 -c -

          rm -rf "${extract_dir}"
          mkdir -p "${extract_dir}"
          unzip -q "${archive}" -d "${extract_dir}"

          src_dir="${extract_dir}"
          if [ -d "${extract_dir}/xcodegen" ]; then
            src_dir="${extract_dir}/xcodegen"
          fi

          test -f "${src_dir}/install.sh" || { echo "::error::XcodeGen install.sh not found in extracted archive"; exit 1; }
          test -f "${src_dir}/bin/xcodegen" || { echo "::error::XcodeGen binary not found in extracted archive"; exit 1; }

          chmod +x "${src_dir}/install.sh"
          chmod +x "${src_dir}/bin/xcodegen"
          sudo "${src_dir}/install.sh" "${install_prefix}"

          command -v xcodegen
          xcodegen --version
          xcodegen --version | grep -F "${XCODEGEN_VERSION}"

      - name: Generate Xcode project
        run: |
          set -euo pipefail
          xcodegen generate
          test -d "$PROJECT_FILE"
          echo "Generated $PROJECT_FILE"

      - name: Check dependency direction
        run: |
          set -euo pipefail
          python3 Scripts/check_dependency_direction.py CamryDiag

      - name: List schemes and targets
        run: |
          set -euo pipefail
          xcodebuild -list -project "$PROJECT_FILE" | tee xcodebuild-list.txt
          python3 - <<'PY'
          import os
          import re
          import sys

          with open("xcodebuild-list.txt", encoding="utf-8") as handle:
              listing = handle.read()

          targets_part = listing.split("Targets:", 1)[1].split("Build Configurations:", 1)[0]
          schemes_part = listing.split("Schemes:", 1)[1]

          for name in (os.environ["APP_TARGET"], os.environ["TEST_TARGET"]):
              if not re.search(r"^\s+" + re.escape(name) + r"\s*$", targets_part, re.MULTILINE):
                  raise SystemExit(f"Missing target: {name}")

          scheme = os.environ["SCHEME"]
          if not re.search(r"^\s+" + re.escape(scheme) + r"\s*$", schemes_part, re.MULTILINE):
              raise SystemExit(f"Missing scheme: {scheme}")
          PY

      - name: Build XCTest filters from suite list
        run: |
          set -euo pipefail
          python3 - <<'PY'
          import os
          import sys

          suites = [value.strip() for value in os.environ["REQUIRED_XCTEST_SUITES"].split(",") if value.strip()]
          target = os.environ["TEST_TARGET"]
          if not suites:
              print("::error::REQUIRED_XCTEST_SUITES is empty.", file=sys.stderr)
              sys.exit(1)

          with open("xctest-filters.txt", "w", encoding="utf-8") as handle:
              for suite in suites:
                  handle.write(f"-only-testing:{target}/{suite}\n")
          print(f"Prepared {len(suites)} XCTest suite filters.")
          PY
          cat xctest-filters.txt

      - name: Select an available iOS Simulator
        run: |
          set -euo pipefail
          SIMULATOR_UDID=$(python3 - <<'PY'
          import json
          import subprocess
          import sys

          listing = subprocess.check_output(["xcrun", "simctl", "list", "devices", "-j"])
          data = json.loads(listing)

          for runtime, devices in data.get("devices", {}).items():
              if not runtime.startswith("com.apple.CoreSimulator.SimRuntime.iOS-"):
                  continue
              for device in devices:
                  if not device.get("isAvailable", False):
                      continue
                  name = device.get("name", "")
                  if name.startswith("iPhone"):
                      print(device["udid"])
                      sys.exit(0)

          print("No available iOS Simulator device found", file=sys.stderr)
          sys.exit(1)
          PY
          )
          echo "Selected simulator UDID: $SIMULATOR_UDID"
          echo "SIMULATOR_UDID=$SIMULATOR_UDID" >> "$GITHUB_ENV"
          xcrun simctl list devices | grep -F "$SIMULATOR_UDID"

      - name: Build application for iOS Simulator
        run: |
          set -euo pipefail
          xcodebuild build \
            -project "$PROJECT_FILE" \
            -scheme "$SCHEME" \
            -configuration Debug \
            -destination 'generic/platform=iOS Simulator' \
            -derivedDataPath "$DERIVED_DATA_PATH" \
            CODE_SIGNING_ALLOWED=NO \
            CODE_SIGNING_REQUIRED=NO \
            CAMRYDIAG_DEVELOPMENT_TEAM= \
            CAMRYDIAG_BUNDLE_IDENTIFIER="$CI_BUNDLE_IDENTIFIER" \
            2>&1 | tee xcodebuild-build.log

      - name: Run XCTest on iOS Simulator
        id: xctest
        run: |
          set -euo pipefail
          XCTEST_FILTERS=()
          while IFS= read -r filter || [ -n "$filter" ]; do
            XCTEST_FILTERS+=("$filter")
          done < xctest-filters.txt
          if [ "${#XCTEST_FILTERS[@]}" -eq 0 ]; then
            echo "::error::No XCTest filters were prepared."
            exit 1
          fi
          xcodebuild test \
            -project "$PROJECT_FILE" \
            -scheme "$SCHEME" \
            -configuration Debug \
            -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" \
            -derivedDataPath "$DERIVED_DATA_PATH" \
            -resultBundlePath "$RESULT_BUNDLE" \
            "${XCTEST_FILTERS[@]}" \
            CODE_SIGNING_ALLOWED=NO \
            CODE_SIGNING_REQUIRED=NO \
            CAMRYDIAG_DEVELOPMENT_TEAM= \
            CAMRYDIAG_BUNDLE_IDENTIFIER="$CI_BUNDLE_IDENTIFIER" \
            2>&1 | tee xctest.log

      - name: Verify XCTest result bundle
        if: ${{ always() && steps.xctest.outcome == 'success' }}
        run: |
          set -euo pipefail
          python3 - <<'PY'
          import json
          import os
          import re
          import subprocess
          import sys

          def fail(message):
              print(f"::error::{message}", file=sys.stderr)
              sys.exit(1)

          bundle = os.environ["RESULT_BUNDLE"]
          if not os.path.isdir(bundle):
              fail(f"XCTest result bundle is missing: {bundle}")

          def xcresult(command, label):
              try:
                  raw = subprocess.check_output(
                      ["xcrun", "xcresulttool", "get", "test-results", command, "--path", bundle],
                      stderr=subprocess.STDOUT,
                  )
              except subprocess.CalledProcessError as error:
                  fail(f"Could not read {label} from XCTest result bundle: {error.output.decode('utf-8', 'replace')}")
              try:
                  return json.loads(raw)
              except json.JSONDecodeError as error:
                  fail(f"XCTest result bundle {label} is not valid JSON: {error}")

          def as_int(value):
              if isinstance(value, dict):
                  value = value.get("value")
              return int(str(value))

          modern_keys = {"totalTestCount", "passedTests", "failedTests", "skippedTests", "expectedFailures"}
          legacy_keys = {"expected", "executed", "passed", "failed", "skipped"}

          def find_summary(node):
              if isinstance(node, dict):
                  if modern_keys.issubset(node.keys()):
                      return ("modern", node)
                  if legacy_keys.issubset(node.keys()):
                      return ("legacy", node)
                  for value in node.values():
                      found = find_summary(value)
                      if found is not None:
                          return found
              elif isinstance(node, list):
                  for value in node:
                      found = find_summary(value)
                      if found is not None:
                          return found
              return None

          summary_result = find_summary(xcresult("summary", "summary"))
          if summary_result is None:
              fail("XCTest result bundle does not contain a complete test summary.")
          summary_format, summary = summary_result

          expected = int(os.environ["EXPECTED_XCTEST_COUNT"])
          if summary_format == "modern":
              checks = (
                  ("totalTestCount", expected),
                  ("passedTests", expected),
                  ("failedTests", 0),
                  ("skippedTests", 0),
                  ("expectedFailures", 0),
              )
          else:
              checks = (
                  ("expected", expected),
                  ("executed", expected),
                  ("passed", expected),
                  ("failed", 0),
                  ("skipped", 0),
              )
          for key, wanted in checks:
              actual = as_int(summary[key])
              if actual != wanted:
                  fail(f"XCTest summary {key} mismatch: expected {wanted}, found {actual}.")

          suites = [value.strip() for value in os.environ["REQUIRED_XCTEST_SUITES"].split(",") if value.strip()]
          try:
              suite_counts = json.loads(os.environ["EXPECTED_XCTEST_SUITE_COUNTS"])
          except json.JSONDecodeError as error:
              fail(f"EXPECTED_XCTEST_SUITE_COUNTS is not valid JSON: {error}")

          if set(suites) != set(suite_counts.keys()):
              fail("XCTest suite list and expected suite counts do not match.")
          if sum(int(value) for value in suite_counts.values()) != expected:
              fail("Sum of expected suite counts does not match EXPECTED_XCTEST_COUNT.")

          tests_json = json.dumps(xcresult("tests", "tests"))
          target = os.environ["TEST_TARGET"]
          pattern = re.escape(target) + r"/([A-Za-z0-9_]+Tests)/(test[A-Za-z0-9_]+)"
          observed = {suite: set() for suite in suites}
          for suite, test_name in re.findall(pattern, tests_json):
              if suite in observed:
                  observed[suite].add(test_name)

          for suite in suites:
              wanted = int(suite_counts[suite])
              actual = len(observed[suite])
              if actual != wanted:
                  fail(f"XCTest suite {suite} executed {actual} tests, expected {wanted}.")

          print(f"Verified {expected} executed XCTest cases across {len(suites)} suites.")
          PY

      - name: Build unsigned iPhone IPA
        run: |
          set -euo pipefail
          xcodebuild build \
            -project "$PROJECT_FILE" \
            -scheme "$DEVICE_SCHEME" \
            -configuration Release \
            -destination 'generic/platform=iOS' \
            -derivedDataPath "$DERIVED_DATA_PATH" \
            CODE_SIGNING_ALLOWED=NO \
            CODE_SIGNING_REQUIRED=NO \
            CAMRYDIAG_DEVELOPMENT_TEAM= \
            CAMRYDIAG_BUNDLE_IDENTIFIER="$CI_BUNDLE_IDENTIFIER" \
            2>&1 | tee iphone-build.log

          APP_PATH="$DERIVED_DATA_PATH/Build/Products/Release-iphoneos/CamryDiag.app"
          if [ ! -d "$APP_PATH" ]; then
            echo "::error::Device app bundle was not produced at $APP_PATH"
            exit 1
          fi

          PACKAGE_DIR="$RUNNER_TEMP/camrydiag-unsigned-ipa"
          mkdir -p "$PACKAGE_DIR/Payload"
          ditto "$APP_PATH" "$PACKAGE_DIR/Payload/CamryDiag.app"
          (cd "$PACKAGE_DIR" && zip -qr "$GITHUB_WORKSPACE/CamryDiag-unsigned.ipa" Payload)
          test -s "$GITHUB_WORKSPACE/CamryDiag-unsigned.ipa"
          echo "Created unsigned iPhone IPA."

      - name: Upload unsigned iPhone IPA
        uses: actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02
        with:
          name: camrydiag-unsigned-iphone-ipa
          path: CamryDiag-unsigned.ipa
          if-no-files-found: error
          retention-days: 7
      - name: Upload build and XCTest logs
        if: ${{ always() }}
        uses: actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02
        with:
          name: camrydiag-build-test-logs
          path: |
            xcodebuild-build.log
            xctest.log
          if-no-files-found: ignore
          retention-days: 7

      - name: Upload XCTest result bundle
        if: ${{ always() && steps.xctest.outcome != 'skipped' }}
        uses: actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02
        with:
          name: camrydiag-xcresult
          path: ${{ env.RESULT_BUNDLE }}
          if-no-files-found: warn
          retention-days: 7
```

### 4.3 CI inventory and discovery evidence

- YAML parses: `True`
- `EXPECTED_XCTEST_COUNT`: `392`
- `REQUIRED_XCTEST_SUITES` entries: `30`
- `EXPECTED_XCTEST_SUITE_COUNTS` entries: `30`
- Sum of expected suite counts: `392`
- Required suite names unique: `True`
- Required suite set equals inventory suite set: `True`
- Actual XCTestCase classes found: `30`
- Actual test functions found: `392`
- Actual suite set equals required suite set: `True`
- Per-suite counts match inventory: `True`
- Duplicate test names within suites: `{}`
- `VehicleProfileEditorTests` inventory count: `17`
- `VehicleProfileEditorTests` actual count: `17`

**Discovery mechanism:** the workflow builds `-only-testing:CamryDiagTests/<suite>` for every suite in `REQUIRED_XCTEST_SUITES`, runs `xcodebuild test`, then reads the `.xcresult` and compares total count and per-suite observed test counts. Static evidence shows all 30 XCTestCase classes are enumerated and per-suite counts match. Actual Xcode test discovery remains unverified until CI runs.

### 4.4 Required suite list

```text
OBDParserFixtureTests
ELMProtocolTests
ELM327ClientQueueTests
ELMEndpointValidatorTests
DiagnosticsUseCaseTests
DiagnosticsViewModelTests
DomainStateTests
DiagnosticReportBuilderTests
DiagnosticReportFormatterTests
ELMInitializationTests
PIDBitmapParserTests
PIDDiscoveryTests
OBDLiveDataDecoderTests
PIDAvailabilityTests
PIDMetadataTests
DTCParserTests
DTCServiceTests
FreezeFrameParserTests
FreezeFrameServiceTests
DiagnosticLogModelTests
DiagnosticLogStoreTests
DiagnosticLogExportTests
DiagnosticLoggingInstrumentationTests
VehicleProfileModelTests
VehicleProfileStoreTests
VehicleProfileUseCaseTests
AppContainerTests
VehicleProfileViewModelTests
VehicleProfileDraftTests
VehicleProfileEditorTests
```

### 4.5 Expected suite counts

```json
{
  "OBDParserFixtureTests": 7,
  "ELMProtocolTests": 3,
  "ELM327ClientQueueTests": 6,
  "ELMEndpointValidatorTests": 3,
  "DiagnosticsUseCaseTests": 11,
  "DiagnosticsViewModelTests": 12,
  "DomainStateTests": 4,
  "DiagnosticReportBuilderTests": 32,
  "DiagnosticReportFormatterTests": 9,
  "ELMInitializationTests": 18,
  "PIDBitmapParserTests": 11,
  "PIDDiscoveryTests": 8,
  "OBDLiveDataDecoderTests": 17,
  "PIDAvailabilityTests": 10,
  "PIDMetadataTests": 6,
  "DTCParserTests": 22,
  "DTCServiceTests": 14,
  "FreezeFrameParserTests": 25,
  "FreezeFrameServiceTests": 19,
  "DiagnosticLogModelTests": 19,
  "DiagnosticLogStoreTests": 41,
  "DiagnosticLogExportTests": 9,
  "DiagnosticLoggingInstrumentationTests": 13,
  "VehicleProfileModelTests": 9,
  "VehicleProfileStoreTests": 7,
  "VehicleProfileUseCaseTests": 5,
  "AppContainerTests": 3,
  "VehicleProfileViewModelTests": 11,
  "VehicleProfileDraftTests": 21,
  "VehicleProfileEditorTests": 17
}
```

### 4.6 Actual suite-to-file/count map

```json
{
  "AppContainerTests": {
    "file": "AppContainerTests.swift",
    "tests": 3
  },
  "DTCParserTests": {
    "file": "DTCParserTests.swift",
    "tests": 22
  },
  "DTCServiceTests": {
    "file": "DTCServiceTests.swift",
    "tests": 14
  },
  "DiagnosticLogExportTests": {
    "file": "DiagnosticLogExportTests.swift",
    "tests": 9
  },
  "DiagnosticLogModelTests": {
    "file": "DiagnosticLogModelTests.swift",
    "tests": 19
  },
  "DiagnosticLogStoreTests": {
    "file": "DiagnosticLogStoreTests.swift",
    "tests": 41
  },
  "DiagnosticLoggingInstrumentationTests": {
    "file": "DiagnosticLoggingInstrumentationTests.swift",
    "tests": 13
  },
  "DiagnosticReportBuilderTests": {
    "file": "DiagnosticReportBuilderTests.swift",
    "tests": 32
  },
  "DiagnosticReportFormatterTests": {
    "file": "DiagnosticReportFormatterTests.swift",
    "tests": 9
  },
  "DiagnosticsUseCaseTests": {
    "file": "DiagnosticsUseCaseTests.swift",
    "tests": 11
  },
  "DiagnosticsViewModelTests": {
    "file": "DiagnosticsViewModelTests.swift",
    "tests": 12
  },
  "DomainStateTests": {
    "file": "DomainStateTests.swift",
    "tests": 4
  },
  "ELM327ClientQueueTests": {
    "file": "ELM327ClientQueueTests.swift",
    "tests": 6
  },
  "ELMEndpointValidatorTests": {
    "file": "ELMEndpointValidatorTests.swift",
    "tests": 3
  },
  "ELMInitializationTests": {
    "file": "ELMInitializationTests.swift",
    "tests": 18
  },
  "ELMProtocolTests": {
    "file": "ELMProtocolTests.swift",
    "tests": 3
  },
  "FreezeFrameParserTests": {
    "file": "FreezeFrameParserTests.swift",
    "tests": 25
  },
  "FreezeFrameServiceTests": {
    "file": "FreezeFrameServiceTests.swift",
    "tests": 19
  },
  "OBDLiveDataDecoderTests": {
    "file": "OBDLiveDataDecoderTests.swift",
    "tests": 17
  },
  "OBDParserFixtureTests": {
    "file": "OBDParserFixtureTests.swift",
    "tests": 7
  },
  "PIDAvailabilityTests": {
    "file": "PIDAvailabilityTests.swift",
    "tests": 10
  },
  "PIDBitmapParserTests": {
    "file": "PIDBitmapParserTests.swift",
    "tests": 11
  },
  "PIDDiscoveryTests": {
    "file": "PIDDiscoveryTests.swift",
    "tests": 8
  },
  "PIDMetadataTests": {
    "file": "PIDMetadataTests.swift",
    "tests": 6
  },
  "VehicleProfileDraftTests": {
    "file": "VehicleProfileDraftTests.swift",
    "tests": 21
  },
  "VehicleProfileEditorTests": {
    "file": "VehicleProfileEditorTests.swift",
    "tests": 17
  },
  "VehicleProfileModelTests": {
    "file": "VehicleProfileModelTests.swift",
    "tests": 9
  },
  "VehicleProfileStoreTests": {
    "file": "VehicleProfileStoreTests.swift",
    "tests": 7
  },
  "VehicleProfileUseCaseTests": {
    "file": "VehicleProfileUseCaseTests.swift",
    "tests": 5
  },
  "VehicleProfileViewModelTests": {
    "file": "VehicleProfileViewModelTests.swift",
    "tests": 11
  }
}
```

### 4.7 VehicleProfileEditorTests test names

```text
testOpeningEditorFromEmptyState
testSuccessfulCreationPersistsProfileAndClosesEditor
testCreationUsesUserConfirmedSource
testCreationUsesInjectedUpdatedAt
testSuccessfulCreationPublishesLoadedState
testSuccessfulCreationPublishesProfileForMainCard
testRequiredFieldValidationErrorsAreMappedToFields
testInvalidModelYearMapsToModelYearField
testInvalidDisplacementMapsToDisplacementField
testInvalidVINMapsToVINField
testDisplacementCommaIsSupportedWhenCreating
testInvalidDraftDoesNotCallSaveOrStorage
testStorageErrorPreservesFormAndEmptyState
testSaveCanBeRetriedAfterStorageError
testSaveEditorDraftIsRejectedWhenStateIsLoaded
testSaveEditorDraftIsRejectedWhenEditorIsClosed
testRejectedLoadedSaveDoesNotReplaceExistingProfile
```

## 5. Static checks

### 5.1 Dependency direction

Command: `python Scripts/check_dependency_direction.py CamryDiag`

```text
Dependency direction OK: 43 source files, negative self-test passed
```

**Exit code:** `0`

### 5.2 `git diff --check`

```text
```

**stderr:**

```text
warning: in the working copy of '.github/workflows/ios-build-test.yml', LF will be replaced by CRLF the next time Git touches it
warning: in the working copy of 'CamryDiag/Presentation/ContentView.swift', LF will be replaced by CRLF the next time Git touches it
warning: in the working copy of 'CamryDiag/Presentation/VehicleProfileDraft.swift', LF will be replaced by CRLF the next time Git touches it
warning: in the working copy of 'CamryDiag/Presentation/VehicleProfileViewModel.swift', LF will be replaced by CRLF the next time Git touches it
warning: in the working copy of 'DEVELOPMENT_STATE.md', LF will be replaced by CRLF the next time Git touches it
warning: in the working copy of 'PROJECT_CONTEXT.md', LF will be replaced by CRLF the next time Git touches it
warning: in the working copy of 'docs/history/STATUS_LOG.md', LF will be replaced by CRLF the next time Git touches it
```

**Exit code:** `0`

### 5.3 Conflict markers and whitespace

`CONFLICT_AND_WHITESPACE_CLEAN`

### 5.4 Allowed/forbidden path scope

- Tracked changes outside expected set: `[]`
- Untracked changes outside expected set: `[]`
- Forbidden tracked diff exit code (0 means no diff): `0`
- OmniRoute present: `False`
- `.opencode/agents/` present: `True`

### 5.5 Local toolchain availability

- `swift`: `ABSENT`
- `swiftc`: `ABSENT`
- `xcodebuild`: `ABSENT`

No local compilation or XCTest execution was possible in this environment.

## 6. Known limitations and review notes

- Swift/Xcode toolchain is absent locally; compilation and XCTest were not run.
- No GitHub Actions CI run exists for the current uncommitted HEAD changes.
- Documentation files still contain the earlier 389-test / 30-suite inventory and 14 editor tests; they were intentionally not modified in this packaging step.
- The current `VehicleProfileEditorTests` do not directly test `presentCreateEditor()` being rejected for `.loaded` or `.failed` states; the guard exists in source, but the loaded-state save tests set `isEditorPresented` directly to exercise the save guard.
- `testRejectedLoadedSaveDoesNotReplaceExistingProfile` uses the same profile values as the loaded state. Its strongest evidence is `saveCallCount() == 0` and unchanged state/store contents; it does not distinguish a write of identical data by value alone.
- Interactive SwiftUI sheet dismissal is not covered by an automated UI test. The sheet uses a standard writable binding to `isEditorPresented`, and the closed-editor save guard is unit-tested.

These are coverage/verification limitations, not observed source-code defects from static inspection.

## 7. Included-file SHA-256 inventory

| Path | SHA-256 |
| --- | --- |
| `.github/workflows/ios-build-test.yml` | `e144297bc1ae9cfe55fb9db27f369557a2a5b6a14b1200d2f0b631436372b059` |
| `CamryDiag/Application/VehicleProfileStorage.swift` | `7de8d5ead8eac9d5464f93fcaa0eb0a34731216f93f9924d74e27ed60317514f` |
| `CamryDiag/Application/VehicleProfileUseCase.swift` | `4d56cadcda284ac7d23b80eff9624fb39d60e01833825cea664865b60790cee1` |
| `CamryDiag/Domain/VehicleProfile.swift` | `f152ea9250ea884966ae13f19b2a1312397db189bf626d9197642081cd4693f0` |
| `CamryDiag/Persistence/JSONVehicleProfileStore.swift` | `9b8b9f400c57bbb7a990e6e8ef541489a083ba848f27edf5cf43842d4f583a74` |
| `CamryDiag/Presentation/ContentView.swift` | `e83be51ca9bb50c5ec78b8713fceedd2a0bde955436b4c28695945656e1532b7` |
| `CamryDiag/Presentation/VehicleProfileDraft.swift` | `617c4781b12416bbb92bd81af3de91296d4232b9f72b380363d99588b9449b28` |
| `CamryDiag/Presentation/VehicleProfileEditorView.swift` | `816ae78bf8f197aaf7111fa3a9e7768f7bbbfc3e3ceda613087c99a2c83e3df9` |
| `CamryDiag/Presentation/VehicleProfileViewModel.swift` | `8a6e25ede025d5ff8ff4b48ae9c6d79c08928846ab5a773585990c025b9932dd` |
| `CamryDiagTests/VehicleProfileDraftTests.swift` | `64e2821091b070bddc108d8e9e8715d68dd369ab2d520934009544d71a4ab939` |
| `CamryDiagTests/VehicleProfileEditorTests.swift` | `ca5c4918f03560c0e60da97c0ca21b42f98acbfefbc37563070a88421abe0ade` |
| `CamryDiagTests/VehicleProfileModelTests.swift` | `a63158bb9593206e8a202b5864868772e98e777ceef32f0124e351f988efc30b` |
| `CamryDiagTests/VehicleProfileStoreTests.swift` | `574a05afc07379083baf745fe9152da2f3d7a22f9e0fc93709384d67abda02bf` |
| `CamryDiagTests/VehicleProfileViewModelTests.swift` | `94a41c84c0375453f56251db6bdc5eb3061f53f217a9002da6ca72d9d5020a41` |
| `DEVELOPMENT_STATE.md` | `c5c8d43d97114e00f2040d25898601796b4979131f4df7c48e4f31d0fd5b6791` |
| `PROJECT_CONTEXT.md` | `f87ef30199384555c00f325742e5f90eea36b0849e013a5cf772cd435d888428` |
| `docs/history/STATUS_LOG.md` | `6bcf6970e9016998ad4953617a3009040225110e0d0709b17b9c078feac85052` |
| `project.yml` | `f7f1298f5cc437a7cfa30bd0153933e9d77c94eb976b3004711a41baee3a9952` |

## 8. Packaging constraints

Only this review package was regenerated. No Swift source, test, existing documentation, project structure, OBD/ELM327/PID/diagnostic code, `.opencode/agents/` content or OmniRoute content was modified by this packaging step.

No commit, push, rebase, amend, reset, stash, checkout or branch switch was performed.
