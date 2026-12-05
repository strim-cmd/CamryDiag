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

    func delete() throws {
        lock.lock()
        defer { lock.unlock() }
        storedProfile = nil
        savedProfile = nil
    }
}

@MainActor
final class VehicleProfileEditorTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)
    private let originalDate = Date(timeIntervalSince1970: 1_600_000_000)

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

    func testOpeningEditorFromLoadedStatePrefillsAllFields() {
        let originalProfile = makeExpectedProfile(
            source: .adapterRead,
            updatedAt: originalDate,
            market: "Europe",
            trim: "Comfort",
            vin: "JTNBE46K073012345"
        )
        let (viewModel, _) = makeLoadedViewModel(profile: originalProfile)

        viewModel.presentEditEditor()

        XCTAssertTrue(viewModel.isEditorPresented)
        XCTAssertTrue(viewModel.isEditingExistingProfile)
        XCTAssertEqual(viewModel.editorDraft, VehicleProfileDraft(profile: originalProfile))
        XCTAssertEqual(viewModel.editorDraft.displayName, "Toyota Camry XV50")
        XCTAssertEqual(viewModel.editorDraft.modelYearText, "2013")
        XCTAssertEqual(viewModel.editorDraft.displacementText, "2.0")
        XCTAssertEqual(viewModel.editorDraft.market, "Europe")
        XCTAssertEqual(viewModel.editorDraft.trim, "Comfort")
        XCTAssertEqual(viewModel.editorDraft.vin, "JTNBE46K073012345")
        XCTAssertTrue(viewModel.editorFieldErrors.isEmpty)
        XCTAssertNil(viewModel.saveError)
    }

    func testEditingUsesInjectedUpdatedAt() {
        let originalProfile = makeExpectedProfile(updatedAt: originalDate)
        let (viewModel, store) = makeLoadedViewModel(profile: originalProfile)

        viewModel.presentEditEditor()
        viewModel.editorDraft.displayName = "Toyota Camry XV50 2.0"
        XCTAssertTrue(viewModel.saveEditorDraft())

        XCTAssertEqual(store.currentSavedProfile()?.updatedAt, fixedDate)
    }

    func testSuccessfulEditPersistsUpdatedProfileAndClosesEditor() {
        let originalProfile = makeExpectedProfile(updatedAt: originalDate)
        let (viewModel, store) = makeLoadedViewModel(profile: originalProfile)

        viewModel.presentEditEditor()
        viewModel.editorDraft.displayName = "Toyota Camry XV50 2.0"
        viewModel.editorDraft.market = "Europe"

        XCTAssertTrue(viewModel.saveEditorDraft())

        guard let savedProfile = store.currentSavedProfile() else {
            return XCTFail("Expected saved profile")
        }
        XCTAssertEqual(savedProfile.displayName, "Toyota Camry XV50 2.0")
        XCTAssertEqual(savedProfile.market, "Europe")
        XCTAssertEqual(savedProfile.updatedAt, fixedDate)
        XCTAssertEqual(store.saveCallCount(), 1)
        XCTAssertEqual(viewModel.state, .loaded(savedProfile))
        XCTAssertFalse(viewModel.isEditorPresented)
        XCTAssertFalse(viewModel.isEditingExistingProfile)
        XCTAssertNil(viewModel.saveError)
        XCTAssertTrue(viewModel.editorFieldErrors.isEmpty)
    }

    func testEditingPreservesOriginalSourceEvenIfDraftSourceDiffers() {
        let originalProfile = makeExpectedProfile(
            source: .adapterRead,
            updatedAt: originalDate
        )
        let (viewModel, store) = makeLoadedViewModel(profile: originalProfile)

        viewModel.presentEditEditor()
        viewModel.editorDraft = makeValidDraft()

        XCTAssertTrue(viewModel.saveEditorDraft())
        XCTAssertEqual(store.currentSavedProfile()?.source, VehicleProfileSource.adapterRead)
    }

    func testEditValidationErrorDoesNotSaveAndKeepsEditorOpen() {
        let originalProfile = makeExpectedProfile(updatedAt: originalDate)
        let (viewModel, store) = makeLoadedViewModel(profile: originalProfile)

        viewModel.presentEditEditor()
        viewModel.editorDraft.make = " "

        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertNotNil(viewModel.editorError(for: .make))
        XCTAssertTrue(viewModel.isEditorPresented)
        XCTAssertTrue(viewModel.isEditingExistingProfile)
        XCTAssertEqual(viewModel.state, .loaded(originalProfile))
        XCTAssertEqual(store.saveCallCount(), 0)
    }

    func testEditStorageErrorPreservesDraftAndLoadedState() throws {
        let originalProfile = makeExpectedProfile(updatedAt: originalDate)
        let (viewModel, store) = makeLoadedViewModel(profile: originalProfile)
        store.setSaveError(VehicleProfileStoreError.writeFailed)

        viewModel.presentEditEditor()
        viewModel.editorDraft.displayName = "Toyota Camry XV50 2.0"
        let draft = viewModel.editorDraft

        XCTAssertFalse(viewModel.saveEditorDraft())

        let message = try XCTUnwrap(VehicleProfileStoreError.writeFailed.errorDescription)
        XCTAssertTrue(viewModel.isEditorPresented)
        XCTAssertTrue(viewModel.isEditingExistingProfile)
        XCTAssertEqual(viewModel.editorDraft, draft)
        XCTAssertEqual(viewModel.state, .loaded(originalProfile))
        XCTAssertEqual(viewModel.saveError, message)
        XCTAssertNil(store.currentSavedProfile())
        XCTAssertEqual(store.saveCallCount(), 1)
    }

    func testEditCanBeRetriedAfterStorageError() {
        let originalProfile = makeExpectedProfile(updatedAt: originalDate)
        let (viewModel, store) = makeLoadedViewModel(profile: originalProfile)
        store.setSaveError(VehicleProfileStoreError.writeFailed)

        viewModel.presentEditEditor()
        viewModel.editorDraft.displayName = "Toyota Camry XV50 2.0"

        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 1)

        store.setSaveError(nil)

        XCTAssertTrue(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 2)
        XCTAssertEqual(store.currentSavedProfile()?.displayName, "Toyota Camry XV50 2.0")
        XCTAssertFalse(viewModel.isEditorPresented)
        XCTAssertNil(viewModel.saveError)
    }

    func testCreateRetryUsesLatestDraftAfterStorageError() {
        let (viewModel, store) = makeEmptyViewModel()
        store.setSaveError(VehicleProfileStoreError.writeFailed)

        viewModel.presentCreateEditor()
        viewModel.editorDraft = makeValidDraft()

        XCTAssertFalse(viewModel.saveEditorDraft())

        viewModel.editorDraft.displayName = "Toyota Camry XV50 2.0"
        viewModel.editorDraft.market = "Europe"
        store.setSaveError(nil)

        XCTAssertTrue(viewModel.saveEditorDraft())
        XCTAssertEqual(viewModel.state, .loaded(makeExpectedProfile(
            displayName: "Toyota Camry XV50 2.0",
            market: "Europe"
        )))
        XCTAssertEqual(store.currentSavedProfile()?.displayName, "Toyota Camry XV50 2.0")
        XCTAssertEqual(store.currentSavedProfile()?.market, "Europe")
        XCTAssertEqual(store.saveCallCount(), 2)
        XCTAssertNil(viewModel.saveError)
    }

    func testEditRetryUsesLatestDraftAfterStorageError() {
        let originalProfile = makeExpectedProfile(updatedAt: originalDate)
        let (viewModel, store) = makeLoadedViewModel(profile: originalProfile)
        store.setSaveError(VehicleProfileStoreError.writeFailed)

        viewModel.presentEditEditor()
        viewModel.editorDraft.displayName = "Первая попытка"
        XCTAssertFalse(viewModel.saveEditorDraft())

        viewModel.editorDraft.displayName = "Toyota Camry XV50 2.0"
        viewModel.editorDraft.market = "Europe"
        store.setSaveError(nil)

        XCTAssertTrue(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 2)
        XCTAssertEqual(store.currentSavedProfile()?.displayName, "Toyota Camry XV50 2.0")
        XCTAssertEqual(store.currentSavedProfile()?.market, "Europe")
        XCTAssertEqual(store.currentSavedProfile()?.updatedAt, fixedDate)
        XCTAssertEqual(viewModel.state, .loaded(makeExpectedProfile(
            displayName: "Toyota Camry XV50 2.0",
            market: "Europe"
        )))
        XCTAssertFalse(viewModel.isEditorPresented)
        XCTAssertNil(viewModel.saveError)
    }

    func testCancelEditDoesNotSaveOrChangeProfile() {
        let originalProfile = makeExpectedProfile(updatedAt: originalDate)
        let (viewModel, store) = makeLoadedViewModel(profile: originalProfile)

        viewModel.presentEditEditor()
        viewModel.dismissEditor()

        XCTAssertFalse(viewModel.isEditorPresented)
        XCTAssertFalse(viewModel.isEditingExistingProfile)
        XCTAssertEqual(viewModel.state, .loaded(originalProfile))
        XCTAssertEqual(store.saveCallCount(), 0)
        XCTAssertNil(store.currentSavedProfile())
        XCTAssertNil(viewModel.saveError)
    }

    func testPresentEditEditorIsRejectedWithoutLoadedProfile() {
        let (viewModel, store) = makeEmptyViewModel()

        viewModel.presentEditEditor()

        XCTAssertFalse(viewModel.isEditorPresented)
        XCTAssertFalse(viewModel.isEditingExistingProfile)
        XCTAssertEqual(viewModel.state, .empty)
        XCTAssertEqual(viewModel.editorDraft, VehicleProfileDraft())
        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 0)
    }

    func testSavingEditAfterDismissIsRejected() {
        let originalProfile = makeExpectedProfile(updatedAt: originalDate)
        let (viewModel, store) = makeLoadedViewModel(profile: originalProfile)

        viewModel.presentEditEditor()
        viewModel.dismissEditor()
        viewModel.editorDraft = makeValidDraft()

        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertEqual(store.saveCallCount(), 0)
        XCTAssertEqual(viewModel.state, .loaded(originalProfile))
        XCTAssertNil(store.currentSavedProfile())
    }

    func testEditRejectsStaleProfileFromReload() {
        let originalProfile = makeExpectedProfile(updatedAt: originalDate)
        let (viewModel, store) = makeLoadedViewModel(profile: originalProfile)
        viewModel.presentEditEditor()

        let replacementProfile = makeExpectedProfile(
            displayName: "Обновлённый автомобиль",
            updatedAt: originalDate
        )
        store.setStoredProfile(replacementProfile)
        viewModel.reload()
        XCTAssertEqual(viewModel.state, .loaded(replacementProfile))

        viewModel.editorDraft.displayName = "Устаревшее изменение"

        XCTAssertFalse(viewModel.saveEditorDraft())
        XCTAssertNotNil(viewModel.saveError)
        XCTAssertTrue(viewModel.isEditorPresented)
        XCTAssertTrue(viewModel.isEditingExistingProfile)
        XCTAssertEqual(viewModel.state, .loaded(replacementProfile))
        XCTAssertEqual(store.saveCallCount(), 0)
        XCTAssertNil(store.currentSavedProfile())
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
        displacementLiters: Double = 2.0,
        displayName: String = "Toyota Camry XV50",
        source: VehicleProfileSource = .userConfirmed,
        updatedAt: Date? = nil,
        market: String? = nil,
        trim: String? = nil,
        vin: String? = nil
    ) -> VehicleProfile {
        VehicleProfile(
            displayName: displayName,
            make: "Toyota",
            model: "Camry",
            generation: "XV50",
            modelYear: 2013,
            engineCode: "1AZ-FE",
            displacementLiters: displacementLiters,
            market: market,
            trim: trim,
            vin: vin,
            source: source,
            updatedAt: updatedAt ?? fixedDate
        )
    }
}
