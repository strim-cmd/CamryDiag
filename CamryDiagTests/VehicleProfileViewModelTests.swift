import Foundation
import XCTest
@testable import CamryDiag

private final class FakeVehicleProfileStore: VehicleProfileStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storedProfile: VehicleProfile?
    private var savedProfile: VehicleProfile?
    private var loadError: Error?
    private var saveError: Error?
    private var deleteError: Error?
    private var loadCalls = 0
    private var deleteCalls = 0
    private var onDelete: (@MainActor () -> Void)?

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

    func setDeleteError(_ error: Error?) {
        lock.lock()
        deleteError = error
        lock.unlock()
    }

    func setOnDelete(_ action: (@MainActor () -> Void)?) {
        lock.lock()
        onDelete = action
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

    func deleteCallCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return deleteCalls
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

    func delete() throws {
        lock.lock()
        deleteCalls += 1
        let error = deleteError
        let action = onDelete
        lock.unlock()

        if let action {
            if #available(iOS 17.0, macOS 14.0, *) {
                MainActor.assumeIsolated {
                    action()
                }
            }
        }

        if let error {
            throw error
        }

        lock.lock()
        storedProfile = nil
        savedProfile = nil
        lock.unlock()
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

    func testDeleteRequestDoesNotChangeStateOrStorage() {
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        store.setStoredProfile(profile)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()

        viewModel.requestDeleteProfile()

        XCTAssertTrue(viewModel.isDeleteConfirmationPresented)
        XCTAssertEqual(viewModel.state, .loaded(profile))
        XCTAssertEqual(store.deleteCallCount(), 0)
        XCTAssertEqual(try? store.load(), profile)
        XCTAssertNil(viewModel.deleteError)
    }

    func testCancelDeleteDoesNotCallStorageOrChangeProfile() {
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        store.setStoredProfile(profile)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()
        viewModel.requestDeleteProfile()

        viewModel.cancelDeleteProfile()

        XCTAssertFalse(viewModel.isDeleteConfirmationPresented)
        XCTAssertEqual(viewModel.state, .loaded(profile))
        XCTAssertEqual(store.deleteCallCount(), 0)
        XCTAssertEqual(try? store.load(), profile)
        XCTAssertNil(viewModel.deleteError)
    }

    func testConfirmedDeleteRemovesProfileAndPublishesEmpty() {
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        store.setStoredProfile(profile)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()
        viewModel.requestDeleteProfile()

        XCTAssertTrue(viewModel.confirmDeleteProfile())

        XCTAssertEqual(store.deleteCallCount(), 1)
        XCTAssertEqual(viewModel.state, .empty)
        XCTAssertFalse(viewModel.isDeleteConfirmationPresented)
        XCTAssertFalse(viewModel.isDeleting)
        XCTAssertNil(viewModel.deleteError)
        XCTAssertNil(try store.load())
    }

    func testDeleteFailurePreservesLoadedProfileAndPublishesError() throws {
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        store.setStoredProfile(profile)
        store.setDeleteError(VehicleProfileStoreError.deleteFailed)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()
        viewModel.requestDeleteProfile()

        XCTAssertFalse(viewModel.confirmDeleteProfile())

        let message = try XCTUnwrap(VehicleProfileStoreError.deleteFailed.errorDescription)
        XCTAssertEqual(store.deleteCallCount(), 1)
        XCTAssertEqual(viewModel.state, .loaded(profile))
        XCTAssertEqual(viewModel.deleteError, message)
        XCTAssertFalse(viewModel.isDeleteConfirmationPresented)
        XCTAssertFalse(viewModel.isDeleting)
        XCTAssertEqual(try store.load(), profile)
    }

    func testDeleteRequestIsRejectedWithoutLoadedProfile() {
        let store = FakeVehicleProfileStore()
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()

        viewModel.requestDeleteProfile()

        XCTAssertFalse(viewModel.isDeleteConfirmationPresented)
        XCTAssertFalse(viewModel.confirmDeleteProfile())
        XCTAssertEqual(store.deleteCallCount(), 0)
        XCTAssertEqual(viewModel.state, .empty)
    }

    func testDeleteIsRejectedWithoutConfirmation() {
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        store.setStoredProfile(profile)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()

        XCTAssertFalse(viewModel.confirmDeleteProfile())

        XCTAssertEqual(store.deleteCallCount(), 0)
        XCTAssertEqual(viewModel.state, .loaded(profile))
        XCTAssertEqual(try? store.load(), profile)
        XCTAssertNil(viewModel.deleteError)
    }

    func testRepeatedDeleteDuringOperationIsIgnored() {
        let store = FakeVehicleProfileStore()
        let profile = makeProfile()
        store.setStoredProfile(profile)
        let viewModel = VehicleProfileViewModel(useCase: VehicleProfileUseCase(store: store))
        viewModel.loadIfNeeded()
        viewModel.requestDeleteProfile()

        var repeatedResult: Bool?
        var deletingDuringOperation: Bool?
        store.setOnDelete {
            deletingDuringOperation = viewModel.isDeleting
            repeatedResult = viewModel.confirmDeleteProfile()
        }

        XCTAssertTrue(viewModel.confirmDeleteProfile())
        XCTAssertEqual(deletingDuringOperation, true)
        XCTAssertEqual(repeatedResult, false)
        XCTAssertEqual(store.deleteCallCount(), 1)
        XCTAssertEqual(viewModel.state, .empty)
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
