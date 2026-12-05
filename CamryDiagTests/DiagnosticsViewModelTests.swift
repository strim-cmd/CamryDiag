import Foundation
import Combine
import XCTest
@testable import CamryDiag

@MainActor
final class DiagnosticsViewModelTests: XCTestCase {
    func testNewConnectionResetsPreviousReportBeforeConnect() async {
        let useCase = ControlledDiagnosticsUseCase()
        useCase.connectResult = .success(useCase.successfulConnectResult())
        let viewModel = DiagnosticsViewModel(useCase: useCase)

        await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")
        XCTAssertEqual(viewModel.diagnosticReport.initialization.status, .success)
        XCTAssertEqual(viewModel.diagnosticReport.session.adapterIdentification, "ELM327 v1.5")
        let generationAfterFirstConnect = viewModel.sessionGeneration

        await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")
        useCase.connectResult = .failure(DiagnosticFailure.transport("новый сбой"))
        await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")

        XCTAssertGreaterThan(viewModel.sessionGeneration, generationAfterFirstConnect)
        XCTAssertEqual(viewModel.diagnosticReport.initialization.status, .readFailed("новый сбой"))
        XCTAssertNil(viewModel.diagnosticReport.session.adapterIdentification)
        XCTAssertNil(viewModel.diagnosticReport.session.protocolBefore)
        XCTAssertNil(viewModel.diagnosticReport.session.protocolAfter)
    }

    func testConnectFailureClassificationPreservesPreciseFailureState() async {
        let cases: [(error: Error, failure: AdapterInitializationFailure)] = [
            (DiagnosticFailure.invalidEndpoint, .unableToConnect("Проверьте IP-адрес и порт адаптера.")),
            (DiagnosticFailure.notConnected, .notConnected("Нет подключения к адаптеру.")),
            (DiagnosticFailure.busy, .adapterRejected("Операция уже выполняется или очередь команд заполнена.")),
            (DiagnosticFailure.adapter("ELM сбой"), .adapterRejected("ELM сбой")),
            (DiagnosticFailure.transport("новый сбой"), .connectionFailure("новый сбой")),
            (DiagnosticFailure.invalidResponse("мусор"), .malformedResponse("мусор")),
            (DiagnosticFailure.cancelled, .cancellation),
            (
                NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "неизвестно"]),
                .unknown("неизвестно")
            )
        ]

        for item in cases {
            let useCase = ControlledDiagnosticsUseCase()
            useCase.connectResult = .failure(item.error)
            let viewModel = DiagnosticsViewModel(useCase: useCase)

            await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")

            XCTAssertEqual(
                viewModel.diagnosticReport.initialization.state,
                .failed(item.failure),
                "Неверное состояние для \(item.failure.description)"
            )
            XCTAssertEqual(viewModel.diagnosticReport.initialization.failure, item.failure)
            XCTAssertEqual(viewModel.diagnosticReport.initialization.status, .readFailed(item.failure.description))
            XCTAssertEqual(viewModel.initializationStatus, item.failure.description)
            XCTAssertEqual(viewModel.initializationError, item.failure.description)
            XCTAssertFalse(viewModel.busy)
        }
    }

    func testDisconnectInvalidatesSession() async {
        let useCase = ControlledDiagnosticsUseCase()
        useCase.connectResult = .success(useCase.successfulConnectResult())
        let viewModel = DiagnosticsViewModel(useCase: useCase)

        await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")
        await waitForCondition { viewModel.isConnected }
        await viewModel.refreshLiveData()
        XCTAssertEqual(viewModel.diagnosticReport.liveData.status, .success)

        let generation = viewModel.sessionGeneration
        useCase.emitDisconnected()
        await waitForCondition { viewModel.sessionGeneration > generation }

        XCTAssertFalse(viewModel.diagnosticReport.session.connection.isConnected)
        XCTAssertEqual(viewModel.diagnosticReport.initialization.status, .notAttempted)
        XCTAssertEqual(viewModel.diagnosticReport.liveData.status, .notAttempted)
        XCTAssertEqual(viewModel.diagnosticReport.dtc.status, .notAttempted)
        XCTAssertEqual(viewModel.diagnosticReport.freezeFrame.status, .notAttempted)
        XCTAssertNil(viewModel.diagnosticReport.session.adapterIdentification)
    }

    func testStaleLiveDataResponseIsRejected() async {
        let useCase = ControlledDiagnosticsUseCase()
        useCase.connectResult = .success(useCase.successfulConnectResult())
        let viewModel = DiagnosticsViewModel(useCase: useCase)

        await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")
        await waitForCondition { viewModel.isConnected }
        useCase.shouldSuspendLiveData = true
        let task = Task { await viewModel.refreshLiveData() }
        await waitForCondition { useCase.pendingLiveData != nil }

        let generation = viewModel.sessionGeneration
        useCase.emitDisconnected()
        await waitForCondition { viewModel.sessionGeneration > generation }

        useCase.completeLiveData(useCase.successfulLiveDataResult())
        await task.value

        XCTAssertEqual(viewModel.sessionGeneration, generation + 1)
        XCTAssertEqual(viewModel.diagnosticReport.liveData.status, .notAttempted)
        XCTAssertTrue(viewModel.diagnosticReport.liveData.parameters.allSatisfy { $0.value == nil })
    }

    func testStaleDTCResultAfterSessionChangeIsRejected() async {
        let useCase = ControlledDiagnosticsUseCase()
        useCase.connectResult = .success(useCase.successfulConnectResult())
        let viewModel = DiagnosticsViewModel(useCase: useCase)

        await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")
        await waitForCondition { viewModel.isConnected }
        useCase.shouldSuspendCodes = true
        let task = Task { await viewModel.readCodes() }
        await waitForCondition { useCase.pendingCodes != nil }

        let generation = viewModel.sessionGeneration
        useCase.emitDisconnected()
        await waitForCondition { viewModel.sessionGeneration > generation }

        useCase.completeCodes(useCase.successfulCodesResult())
        await task.value

        XCTAssertEqual(viewModel.diagnosticReport.dtc.status, .notAttempted)
        XCTAssertEqual(viewModel.dtcStates[.stored], .notRead)
    }

    func testStaleFreezeFrameResultAfterSessionChangeIsRejected() async {
        let useCase = ControlledDiagnosticsUseCase()
        useCase.connectResult = .success(useCase.successfulConnectResult())
        let viewModel = DiagnosticsViewModel(useCase: useCase)

        await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")
        await waitForCondition { viewModel.isConnected }
        useCase.shouldSuspendFreezeFrame = true
        let task = Task { await viewModel.readFreezeFrame(frame: 0) }
        await waitForCondition { useCase.pendingFreezeFrame != nil }

        let generation = viewModel.sessionGeneration
        useCase.emitDisconnected()
        await waitForCondition { viewModel.sessionGeneration > generation }

        useCase.completeFreezeFrame(
            FreezeFrameResult(
                state: .unavailable("старый кадр"),
                log: DiagnosticLog(text: "Freeze frame"),
                readAt: Date()
            )
        )
        await task.value

        XCTAssertEqual(viewModel.diagnosticReport.freezeFrame.status, .notAttempted)
        XCTAssertEqual(viewModel.freezeFrameState, .notRead)
    }

    func testDisconnectionDuringInFlightOperationReleasesBusy() async {
        let useCase = ControlledDiagnosticsUseCase()
        useCase.connectResult = .success(useCase.successfulConnectResult())
        let viewModel = DiagnosticsViewModel(useCase: useCase)

        await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")
        await waitForCondition { viewModel.isConnected }
        useCase.shouldSuspendLiveData = true
        let task = Task { await viewModel.refreshLiveData() }
        await waitForCondition { useCase.pendingLiveData != nil }
        XCTAssertTrue(viewModel.busy)

        let generation = viewModel.sessionGeneration
        useCase.emitDisconnected()
        await waitForCondition { viewModel.sessionGeneration > generation }

        useCase.completeLiveData(useCase.successfulLiveDataResult())
        await task.value

        XCTAssertFalse(viewModel.busy)
        XCTAssertEqual(viewModel.diagnosticReport.liveData.status, .notAttempted)
        XCTAssertTrue(viewModel.parameterReadings.isEmpty)
    }

    func testInitializationInProgressIsVisible() async {
        let useCase = ControlledDiagnosticsUseCase()
        useCase.shouldSuspendConnect = true
        let viewModel = DiagnosticsViewModel(useCase: useCase)

        let task = Task { await viewModel.toggleConnection(host: "192.0.2.1", port: "35000") }
        await waitForCondition { useCase.pendingConnect != nil }

        XCTAssertEqual(viewModel.diagnosticReport.initialization.status, .inProgress)
        XCTAssertNil(viewModel.diagnosticReport.initialization.adapterIdentification)
        XCTAssertTrue(viewModel.diagnosticReport.liveData.parameters.allSatisfy { $0.status == .notAttempted })

        useCase.completeConnect(useCase.successfulConnectResult())
        await task.value

        XCTAssertEqual(viewModel.diagnosticReport.initialization.status, .success)
    }

    func testLiveDataInProgressIsVisible() async {
        let useCase = ControlledDiagnosticsUseCase()
        useCase.connectResult = .success(useCase.successfulConnectResult())
        let viewModel = DiagnosticsViewModel(useCase: useCase)

        await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")
        await waitForCondition { viewModel.isConnected }
        useCase.shouldSuspendLiveData = true
        let task = Task { await viewModel.refreshLiveData() }
        await waitForCondition { useCase.pendingLiveData != nil }

        XCTAssertEqual(viewModel.diagnosticReport.liveData.status, .inProgress)
        XCTAssertTrue(viewModel.diagnosticReport.liveData.parameters.allSatisfy { $0.value == nil })

        useCase.completeLiveData(useCase.successfulLiveDataResult())
        await task.value

        XCTAssertEqual(viewModel.diagnosticReport.liveData.status, .success)
        XCTAssertEqual(viewModel.diagnosticReport.liveData.parameters.first(where: { $0.id == .engineRPM })?.value, 1726)
    }

    func testConcurrentOperationProtection() async {
        let useCase = ControlledDiagnosticsUseCase()
        useCase.connectResult = .success(useCase.successfulConnectResult())
        let viewModel = DiagnosticsViewModel(useCase: useCase)

        await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")
        await waitForCondition { viewModel.isConnected }
        useCase.shouldSuspendLiveData = true
        let task = Task { await viewModel.refreshLiveData() }
        await waitForCondition { useCase.pendingLiveData != nil }

        await viewModel.refreshPIDSupport()
        await viewModel.readCodes()
        await viewModel.readFreezeFrame(frame: 0)

        XCTAssertEqual(useCase.discoverCalls, 0)
        XCTAssertEqual(useCase.readCodesCalls, 0)
        XCTAssertEqual(useCase.freezeFrameCalls, 0)

        useCase.completeLiveData(useCase.successfulLiveDataResult())
        await task.value
    }

    func testViewModelCreatesStableSessionAndDistinctOperationCorrelations() async {
        let useCase = ControlledDiagnosticsUseCase()
        useCase.connectResult = .success(useCase.successfulConnectResult())
        let viewModel = DiagnosticsViewModel(useCase: useCase)

        await viewModel.toggleConnection(host: "192.0.2.1", port: "35000")
        await waitForCondition { viewModel.isConnected }
        await viewModel.refreshLiveData()

        let connectCorrelation = useCase.connectCorrelations.first ?? nil
        let liveDataCorrelation = useCase.liveDataCorrelations.first ?? nil
        XCTAssertNotNil(connectCorrelation)
        XCTAssertNotNil(liveDataCorrelation)
        XCTAssertEqual(connectCorrelation?.sessionIdentifier, liveDataCorrelation?.sessionIdentifier)
        XCTAssertNotEqual(connectCorrelation?.operationIdentifier, liveDataCorrelation?.operationIdentifier)
    }

    func testAdapterControlledInitializationTextIsSanitizedInReportAndViewModel() async {
        let base = ELMInitializationFixtures.successfulReport()
        let hostile = ELMInitializationReport(
            outcome: .initialized,
            adapterIdentification: "ELM327 Bearer abc%20def password: hunter2 //user:pass@router.local:35000 ssid HomeWiFi 127.0.0.1",
            protocolBefore: "ISO 15765-4 Authorization: Basic abc123\nssid: OfficeWiFi",
            protocolAfter: "ISO 15765-4 fe80::1%en0 [2001:db8::1]:443 \"secret\": \"quoted\"",
            ecuCommunication: base.ecuCommunication,
            steps: base.steps,
            rawObdResponse: base.rawObdResponse,
            transcript: base.transcript,
            startedAt: base.startedAt,
            finishedAt: base.finishedAt
        )
        let session = FakeDiagnosticSession()
        session.setInitializeResult(.success(hostile))
        session.setResponse("410000000000>", for: OBDCommand.supportedPIDs.rawValue)
        let viewModel = DiagnosticsViewModel(useCase: DiagnosticsUseCase(session: session))

        await viewModel.toggleConnection(host: "adapter.invalid", port: "35000")

        let report = viewModel.diagnosticReport
        let exposed = [
            report.session.adapterIdentification ?? "",
            report.session.protocolBefore ?? "",
            report.session.protocolAfter ?? "",
            report.initialization.adapterIdentification ?? "",
            report.initialization.protocolBefore ?? "",
            report.initialization.protocolAfter ?? "",
            viewModel.adapterIdentification,
            viewModel.protocolBefore,
            viewModel.protocolAfter
        ].joined(separator: " ")

        XCTAssertFalse(exposed.contains("abc%20def"))
        XCTAssertFalse(exposed.contains("hunter2"))
        XCTAssertFalse(exposed.contains("user:pass"))
        XCTAssertFalse(exposed.contains("HomeWiFi"))
        XCTAssertFalse(exposed.contains("OfficeWiFi"))
        XCTAssertFalse(exposed.contains("router.local"))
        XCTAssertFalse(exposed.contains("127.0.0.1"))
        XCTAssertFalse(exposed.contains("35000"))
        XCTAssertFalse(exposed.contains("abc123"))
        XCTAssertFalse(exposed.contains("fe80::1%en0"))
        XCTAssertFalse(exposed.contains("2001:db8::1"))
        XCTAssertFalse(exposed.contains("quoted"))
        XCTAssertTrue(exposed.contains("ELM327"))
        XCTAssertTrue(exposed.contains("ISO 15765-4"))
    }

    @discardableResult
    private func waitForCondition(_ condition: @MainActor () -> Bool) async -> Bool {
        for _ in 0..<200 {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Condition was not satisfied")
        return false
    }
}

@MainActor
private final class ControlledDiagnosticsUseCase: DiagnosticsUseCaseProtocol {
    private nonisolated let stateSubject = PassthroughSubject<DiagnosticConnectionState, Never>()
    nonisolated let pidSupportCache = PIDSupportCache()

    nonisolated var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> {
        stateSubject.eraseToAnyPublisher()
    }

    var connectResult: Result<AdapterInitializationResult, Error> = .success(
        AdapterInitializationResult(
            report: ControlledFixtures.initializationReport(),
            pidSupport: ControlledFixtures.pidSupportReport(),
            log: DiagnosticLog(text: "Подключено"),
            initializationLog: DiagnosticLog(text: "Инициализация"),
            pidSupportLog: DiagnosticLog(text: "PID")
        )
    )
    var shouldSuspendConnect = false
    var pendingConnect: CheckedContinuation<AdapterInitializationResult, Error>?
    var shouldSuspendLiveData = false
    var pendingLiveData: CheckedContinuation<LiveDataResult, Error>?
    var shouldSuspendCodes = false
    var pendingCodes: CheckedContinuation<DTCResult, Never>?
    var shouldSuspendFreezeFrame = false
    var pendingFreezeFrame: CheckedContinuation<FreezeFrameResult, Never>?
    private(set) var connectCalls = 0
    private(set) var connectCorrelations: [DiagnosticCorrelation?] = []
    private(set) var liveDataCorrelations: [DiagnosticCorrelation?] = []
    private(set) var discoverCalls = 0
    private(set) var readCodesCalls = 0
    private(set) var freezeFrameCalls = 0

    func connect(host: String, port: UInt16, correlation: DiagnosticCorrelation?) async throws -> AdapterInitializationResult {
        connectCalls += 1
        connectCorrelations.append(correlation)
        let result = connectResult
        if case .success = result {
            stateSubject.send(DiagnosticConnectionState(isConnected: true, status: "Подключено"))
        }
        if shouldSuspendConnect {
            return try await withCheckedThrowingContinuation { continuation in
                pendingConnect = continuation
            }
        }
        return try result.get()
    }

    func disconnect(correlation: DiagnosticCorrelation?) async {
        stateSubject.send(DiagnosticConnectionState(isConnected: false, status: "Не подключено"))
    }

    func emitDisconnected() {
        stateSubject.send(DiagnosticConnectionState(isConnected: false, status: "Соединение потеряно"))
    }

    func completeConnect(_ result: AdapterInitializationResult) {
        pendingConnect?.resume(returning: result)
        pendingConnect = nil
    }

    func discoverSupportedPIDs(correlation: DiagnosticCorrelation?) async -> PIDSupportResult {
        discoverCalls += 1
        let report = ControlledFixtures.pidSupportReport()
        pidSupportCache.update(report)
        return PIDSupportResult(report: report, log: DiagnosticLog(text: "PID"))
    }

    func refreshLiveData(correlation: DiagnosticCorrelation?) async throws -> LiveDataResult {
        liveDataCorrelations.append(correlation)
        if shouldSuspendLiveData {
            return try await withCheckedThrowingContinuation { continuation in
                pendingLiveData = continuation
            }
        }
        return successfulLiveDataResult()
    }

    func completeLiveData(_ result: LiveDataResult) {
        pendingLiveData?.resume(returning: result)
        pendingLiveData = nil
    }

    func readCodes(correlation: DiagnosticCorrelation?) async -> DTCResult {
        readCodesCalls += 1
        if shouldSuspendCodes {
            return await withCheckedContinuation { continuation in
                pendingCodes = continuation
            }
        }
        return DTCResult(
            states: Dictionary(uniqueKeysWithValues: DTCCategory.allCases.map { ($0, DTCReadState.empty) }),
            log: DiagnosticLog(text: "DTC")
        )
    }

    func completeCodes(_ result: DTCResult) {
        pendingCodes?.resume(returning: result)
        pendingCodes = nil
    }

    func readFreezeFrame(frame: UInt8, correlation: DiagnosticCorrelation?) async -> FreezeFrameResult {
        freezeFrameCalls += 1
        if shouldSuspendFreezeFrame {
            return await withCheckedContinuation { continuation in
                pendingFreezeFrame = continuation
            }
        }
        return FreezeFrameResult(state: .notRead, log: DiagnosticLog(text: "Freeze frame"), readAt: Date())
    }

    func completeFreezeFrame(_ result: FreezeFrameResult) {
        pendingFreezeFrame?.resume(returning: result)
        pendingFreezeFrame = nil
    }

    func successfulCodesResult() -> DTCResult {
        DTCResult(
            states: [.stored: .success([DiagnosticCode(code: "P0133", category: .stored)])],
            log: DiagnosticLog(text: "DTC")
        )
    }

    func successfulConnectResult() -> AdapterInitializationResult {
        AdapterInitializationResult(
            report: ControlledFixtures.initializationReport(),
            pidSupport: ControlledFixtures.pidSupportReport(),
            log: DiagnosticLog(text: "Подключено"),
            initializationLog: DiagnosticLog(text: "Инициализация"),
            pidSupportLog: DiagnosticLog(text: "PID")
        )
    }

    func successfulLiveDataResult() -> LiveDataResult {
        let metadata = OBDMetadataCatalog.metadata(for: .engineRPM)!
        let decoded = OBDDecodedValue(
            id: .engineRPM,
            value: 1726,
            unit: metadata.standard.unit,
            rawResponse: "410C0C64",
            rawBytes: [],
            decoderID: "test.decoder",
            decodedAt: Date()
        )
        let reading = PIDParameterReading(
            id: .engineRPM,
            metadata: metadata,
            support: .supported,
            read: .value(decoded)
        )
        return LiveDataResult(
            snapshot: LiveDataSnapshot(
                rpm: 1726,
                coolant: nil,
                speed: nil,
                parameters: [.engineRPM: reading]
            ),
            log: DiagnosticLog(text: "Live Data")
        )
    }

}

private enum ControlledFixtures {
    static func initializationReport() -> AdapterInitializationReport {
        AdapterInitializationReport(
            state: .initialized,
            adapterIdentification: "ELM327 v1.5",
            protocolBefore: "ISO 15765-4 (CAN 11/500)",
            protocolAfter: "ISO 15765-4 (CAN 11/500)",
            ecuCommunication: .responded,
            ecuRawResponse: "7F 01 00",
            failure: nil,
            commands: [],
            transcript: [],
            startedAt: Date(),
            finishedAt: Date()
        )
    }

    static func pidSupportReport() -> PIDSupportReport {
        PIDSupportReport(
            state: .completed,
            supportedPIDs: [0x0C],
            processedRanges: [],
            unconfirmedRanges: [],
            failure: nil,
            discoveredAt: Date()
        )
    }
}
