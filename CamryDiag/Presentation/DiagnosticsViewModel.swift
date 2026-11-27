import Foundation
import Combine

@MainActor
final class DiagnosticsViewModel: ObservableObject {
    @Published private(set) var isConnected = false
    @Published private(set) var statusText = "Не подключено"
    @Published private(set) var rpm = "—"
    @Published private(set) var coolant = "—"
    @Published private(set) var speed = "—"
    @Published private(set) var parameterReadings: [OBDParameterID: PIDParameterReading] = [:]
    @Published private(set) var dtcStates: [DTCCategory: DTCReadState] = Dictionary(
        uniqueKeysWithValues: DTCCategory.allCases.map { ($0, DTCReadState.notRead) }
    )
    @Published private(set) var log = "Готово к подключению."
    @Published private(set) var busy = false
    @Published private(set) var initializationStatus = "Не инициализировано"
    @Published private(set) var adapterIdentification = "—"
    @Published private(set) var protocolBefore = "—"
    @Published private(set) var protocolAfter = "—"
    @Published private(set) var initializationError = "—"
    @Published private(set) var pidSupportStatus = "Не определено"
    @Published private(set) var pidSupportedPIDs = "—"
    @Published private(set) var pidDiscoveryError = "—"
    @Published private(set) var freezeFrameState: FreezeFrameReadState = .notRead
    @Published private(set) var diagnosticReport: DiagnosticReport
    @Published private(set) var sessionGeneration: UInt64 = 0

    private let useCase: DiagnosticsUseCaseProtocol
    private let reportBuilder: DiagnosticReportBuilding
    private var sessionStartedAt: Date
    private var connectionState: DiagnosticConnectionState
    private var initializationReport: AdapterInitializationReport?
    private var initializationInProgress = false
    private var initializationLog: DiagnosticLog?
    private var pidSupportReport: PIDSupportReport?
    private var pidDiscoveryInProgress = false
    private var pidCacheValid = false
    private var pidLog: DiagnosticLog?
    private var liveDataResult: LiveDataResult?
    private var liveDataInProgress = false
    private var dtcResult: DTCResult?
    private var freezeFrameResult: FreezeFrameResult?
    private var wasConnected = false
    private var stateCancellable: AnyCancellable?

    init(
        useCase: DiagnosticsUseCaseProtocol,
        reportBuilder: DiagnosticReportBuilding = DiagnosticReportBuilder()
    ) {
        let startedAt = Date()
        let initialConnection = DiagnosticConnectionState(isConnected: false, status: "Не подключено")
        self.sessionStartedAt = startedAt
        self.connectionState = initialConnection
        self.useCase = useCase
        self.reportBuilder = reportBuilder
        self.diagnosticReport = reportBuilder.makeReport(
            from: DiagnosticReportInputs(
                sessionStartedAt: startedAt,
                generatedAt: startedAt,
                connection: initialConnection
            )
        )
        self.stateCancellable = nil
        observe()
    }

    func toggleConnection(host: String, port: String) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }

        if isConnected {
            let generation = sessionGeneration
            await useCase.disconnect()
            if generation == sessionGeneration {
                connectionState = DiagnosticConnectionState(isConnected: false, status: "Не подключено")
                isConnected = false
                invalidateSession()
            }
            log = "Соединение закрыто."
            return
        }

        let generation = beginNewSession()
        guard let parsedPort = UInt16(port) else {
            let failure = initializationFailure(from: DiagnosticFailure.invalidEndpoint)
            initializationInProgress = false
            applyInitialization(failedInitializationReport(failure))
            initializationLog = DiagnosticLog(text: failure.description)
            log = failure.description
            rebuildReport()
            return
        }

        initializationInProgress = true
        applyInitializationState(.initializing)
        rebuildReport()

        do {
            let result = try await useCase.connect(host: host, port: parsedPort)
            guard generation == sessionGeneration else { return }
            initializationInProgress = false
            applyInitialization(result.report)
            initializationLog = result.initializationLog
            pidSupportReport = result.pidSupport
            pidLog = result.pidSupportLog
            pidCacheValid = result.pidSupport.state != .notDiscovered
            applyPIDSupport(result.pidSupport)
            log = result.log.text
            rebuildReport()
        } catch {
            guard generation == sessionGeneration else { return }
            initializationInProgress = false
            let failure = initializationFailure(from: error)
            applyInitialization(failedInitializationReport(failure))
            initializationLog = DiagnosticLog(text: error.localizedDescription)
            log = error.localizedDescription
            rebuildReport()
        }
    }

    func refreshPIDSupport() async {
        guard !busy, isConnected else { return }
        busy = true
        defer { busy = false }

        let generation = sessionGeneration
        pidDiscoveryInProgress = true
        pidCacheValid = false
        applyPIDSupport(
            PIDSupportReport(
                state: .discovering,
                supportedPIDs: [],
                processedRanges: [],
                unconfirmedRanges: [],
                failure: nil,
                discoveredAt: nil
            )
        )
        rebuildReport()

        let result = await useCase.discoverSupportedPIDs()
        guard generation == sessionGeneration else { return }
        pidDiscoveryInProgress = false
        pidCacheValid = result.report.state != .discovering
        pidLog = result.log
        applyPIDSupport(result.report)
        log = result.log.text
        rebuildReport()
    }

    func refreshLiveData() async {
        guard !busy, isConnected else { return }
        busy = true
        defer { busy = false }

        let generation = sessionGeneration
        liveDataInProgress = true
        liveDataResult = nil
        clearLiveMeasurements()
        rebuildReport()

        do {
            let result = try await useCase.refreshLiveData()
            guard generation == sessionGeneration else { return }
            liveDataInProgress = false
            liveDataResult = result
            applyLiveData(result.snapshot)
            log = result.log.text
            rebuildReport()
        } catch {
            guard generation == sessionGeneration else { return }
            liveDataInProgress = false
            let result = failedLiveDataResult(message: error.localizedDescription)
            liveDataResult = result
            applyLiveData(result.snapshot)
            log = error.localizedDescription
            rebuildReport()
        }
    }

    func readCodes() async {
        guard !busy, isConnected else { return }
        busy = true
        defer { busy = false }

        let generation = sessionGeneration
        let reading = DTCResult(
            states: Dictionary(
                uniqueKeysWithValues: DTCCategory.allCases.map { ($0, DTCReadState.reading) }
            ),
            readAt: Date(),
            log: DiagnosticLog(text: "Чтение…")
        )
        dtcResult = reading
        dtcStates = reading.states
        rebuildReport()

        let result = await useCase.readCodes()
        guard generation == sessionGeneration else { return }
        dtcResult = result
        dtcStates = result.states
        log = result.log.text
        rebuildReport()
    }

    func readFreezeFrame(frame: UInt8) async {
        guard !busy, isConnected else { return }
        busy = true
        defer { busy = false }

        let generation = sessionGeneration
        let reading = FreezeFrameResult(
            state: .reading,
            log: DiagnosticLog(text: "Чтение…"),
            readAt: Date()
        )
        freezeFrameResult = reading
        freezeFrameState = reading.state
        rebuildReport()

        let result = await useCase.readFreezeFrame(frame: frame)
        guard generation == sessionGeneration else { return }
        freezeFrameResult = result
        freezeFrameState = result.state
        log = result.log.text
        rebuildReport()
    }

    func dtcCodes(for category: DTCCategory) -> [DiagnosticCode] {
        guard case .success(let codes) = dtcStates[category] ?? .notRead else { return [] }
        return codes
    }

    func dtcStatusText(for category: DTCCategory) -> String {
        DiagnosticReportFormatter.dtcStatusText(dtcStates[category] ?? .notRead)
    }

    func dtcSourceText(for code: DiagnosticCode) -> String {
        DiagnosticReportFormatter.dtcSourceText(for: code)
    }

    func freezeFrameStatusText() -> String {
        DiagnosticReportFormatter.freezeFrameStatusText(freezeFrameState)
    }

    func freezeFrameParameters() -> [FreezeFrameParameter] {
        guard case .success(let snapshot) = freezeFrameState else { return [] }
        return OBDParameterID.allCases.compactMap { snapshot.parameters[$0] }
    }

    func freezeFrameValueText(for parameter: FreezeFrameParameter) -> String {
        DiagnosticReportFormatter.freezeFrameValueText(for: parameter)
    }

    func freezeFrameAvailabilityText(for parameter: FreezeFrameParameter) -> String {
        DiagnosticReportFormatter.freezeFrameAvailabilityText(for: parameter)
    }

    func displayValue(for reading: PIDParameterReading) -> String {
        DiagnosticReportFormatter.liveValueText(for: reading)
    }

    func availabilityText(for reading: PIDParameterReading) -> String {
        DiagnosticReportFormatter.availabilityText(reading.availability)
    }

    private func beginNewSession() -> UInt64 {
        sessionGeneration += 1
        sessionStartedAt = Date()
        resetSessionData()
        return sessionGeneration
    }

    private func invalidateSession() {
        sessionGeneration += 1
        sessionStartedAt = Date()
        wasConnected = false
        resetSessionData()
    }

    private func resetSessionData() {
        initializationReport = nil
        initializationInProgress = false
        initializationLog = nil
        applyInitializationState(.notInitialized)
        adapterIdentification = "—"
        protocolBefore = "—"
        protocolAfter = "—"
        initializationError = "—"

        pidSupportReport = nil
        pidDiscoveryInProgress = false
        pidCacheValid = false
        pidLog = nil
        applyPIDSupport(.notDiscovered)

        clearLiveMeasurements()
        liveDataResult = nil
        liveDataInProgress = false
        dtcResult = nil
        freezeFrameResult = nil
        dtcStates = Dictionary(
            uniqueKeysWithValues: DTCCategory.allCases.map { ($0, DTCReadState.notRead) }
        )
        freezeFrameState = .notRead
        rebuildReport()
    }

    private func clearLiveMeasurements() {
        rpm = "—"
        coolant = "—"
        speed = "—"
        parameterReadings = [:]
    }

    private func applyInitialization(_ report: AdapterInitializationReport) {
        initializationReport = report
        applyInitializationState(report.state)
        adapterIdentification = report.adapterIdentification ?? "—"
        protocolBefore = report.protocolBefore ?? "—"
        protocolAfter = report.protocolAfter ?? "—"
        initializationError = report.failure?.description ?? "—"
    }

    private func applyInitializationState(_ state: AdapterInitializationState) {
        switch state {
        case .notInitialized:
            initializationStatus = "Не инициализировано"
        case .initializing:
            initializationStatus = "Инициализация…"
        case .initialized:
            initializationStatus = "Инициализировано"
        case .partiallyInitialized(let failure):
            initializationStatus = "Частично: \(failure.description)"
        case .adapterError(let failure):
            initializationStatus = "Ошибка адаптера: \(failure.description)"
        case .ecuCommunicationUnavailable(let failure):
            initializationStatus = "ECU не отвечает: \(failure.description)"
        case .failed(let failure):
            initializationStatus = failure.description
        }
    }

    private func applyLiveData(_ snapshot: LiveDataSnapshot) {
        rpm = snapshot.rpm.map(String.init) ?? "Н/Д"
        coolant = snapshot.coolant.map(String.init) ?? "Н/Д"
        speed = snapshot.speed.map(String.init) ?? "Н/Д"
        parameterReadings = snapshot.parameters
    }

    private func applyPIDSupport(_ report: PIDSupportReport) {
        pidSupportReport = report
        switch report.state {
        case .notDiscovered:
            pidSupportStatus = "Не определено"
        case .discovering:
            pidSupportStatus = "Поиск…"
        case .completed:
            pidSupportStatus = "Завершён"
        case .partiallyDiscovered(let failure):
            pidSupportStatus = "Частично: \(failure.description)"
        case .failed(let failure):
            pidSupportStatus = "Ошибка: \(failure.description)"
        }
        pidSupportedPIDs = DiagnosticReportFormatter.pidListText(report.supportedPIDs)
        pidDiscoveryError = report.failure?.description ?? "—"
    }

    private func observe() {
        stateCancellable = useCase.statePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    let connectionLost = self.wasConnected && !state.isConnected
                    self.wasConnected = state.isConnected
                    self.connectionState = state
                    self.isConnected = state.isConnected
                    self.statusText = state.status
                    if connectionLost {
                        self.invalidateSession()
                    } else {
                        self.rebuildReport()
                    }
                }
            }
    }

    private func rebuildReport() {
        let cached = useCase.pidSupportCache.report()
        let visibleCache = pidCacheValid && cached.state != .notDiscovered ? cached : nil
        diagnosticReport = reportBuilder.makeReport(
            from: DiagnosticReportInputs(
                sessionStartedAt: sessionStartedAt,
                generatedAt: Date(),
                connection: connectionState,
                initialization: initializationReport,
                initializationInProgress: initializationInProgress,
                initializationLog: initializationLog,
                pidSupport: pidSupportReport,
                cachedPIDSupport: visibleCache,
                pidDiscoveryInProgress: pidDiscoveryInProgress,
                pidLog: pidLog,
                liveData: liveDataResult,
                liveDataInProgress: liveDataInProgress,
                dtc: dtcResult,
                freezeFrame: freezeFrameResult
            )
        )
    }

    private func initializationFailure(from error: Error) -> AdapterInitializationFailure {
        if let failure = error as? AdapterInitializationFailure { return failure }
        guard let failure = error as? DiagnosticFailure else {
            return .unknown(error.localizedDescription)
        }
        switch failure {
        case .invalidEndpoint: return .unableToConnect(failure.localizedDescription)
        case .notConnected: return .notConnected(failure.localizedDescription)
        case .busy: return .adapterRejected(failure.localizedDescription)
        case .adapter(let message): return .adapterRejected(message)
        case .transport(let message): return .connectionFailure(message)
        case .invalidResponse(let message): return .malformedResponse(message)
        case .cancelled: return .cancellation
        }
    }

    private func failedInitializationReport(_ failure: AdapterInitializationFailure) -> AdapterInitializationReport {
        let now = Date()
        return AdapterInitializationReport(
            state: .failed(failure),
            adapterIdentification: nil,
            protocolBefore: nil,
            protocolAfter: nil,
            ecuCommunication: .notChecked,
            failure: failure,
            commands: [],
            transcript: [],
            startedAt: now,
            finishedAt: now
        )
    }

    private func failedLiveDataResult(message: String) -> LiveDataResult {
        var parameters: [OBDParameterID: PIDParameterReading] = [:]
        for id in OBDParameterID.allCases {
            guard let metadata = OBDMetadataCatalog.metadata(for: id) else { continue }
            parameters[id] = PIDParameterReading(
                id: id,
                metadata: metadata,
                support: useCase.pidSupportCache.supportStatus(for: metadata.standard.pid),
                read: .readError(message)
            )
        }
        return LiveDataResult(
            snapshot: LiveDataSnapshot(rpm: nil, coolant: nil, speed: nil, parameters: parameters),
            log: DiagnosticLog(text: message)
        )
    }
}
