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

    private var initializationState: AdapterInitializationState = .notInitialized
    private let useCase: DiagnosticsUseCaseProtocol
    private var stateCancellable: AnyCancellable?

    init(useCase: DiagnosticsUseCaseProtocol) {
        self.useCase = useCase
        self.stateCancellable = nil
        observe()
    }

    func toggleConnection(host: String, port: String) async {
        busy = true
        defer { busy = false }

        do {
            if isConnected {
                await useCase.disconnect()
                resetDiagnostics()
                resetInitialization()
                resetPIDSupport()
                log = "Соединение закрыто."
            } else {
                guard let parsedPort = UInt16(port) else {
                    throw DiagnosticFailure.invalidEndpoint
                }
                initializationState = .initializing
                initializationStatus = "Инициализация…"
                let result = try await useCase.connect(host: host, port: parsedPort)
                applyInitialization(result.report)
                applyPIDSupport(result.pidSupport)
                log = result.log.text
            }
        } catch {
            resetDiagnostics()
            resetPIDSupport()
            let failure = AdapterInitializationFailure.unknown(error.localizedDescription)
            applyInitializationState(.adapterError(failure))
            initializationError = failure.description
            log = error.localizedDescription
        }
    }

    func refreshPIDSupport() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }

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
        let result = await useCase.discoverSupportedPIDs()
        applyPIDSupport(result.report)
        log = result.log.text
    }

    @MainActor
    func refreshLiveData() async {

        busy = true
        defer { busy = false }

        do {
            let result = try await useCase.refreshLiveData()
            applyLiveData(result.snapshot)
            log = result.log.text
        } catch {
            log = error.localizedDescription
        }
    }

    func readCodes() async {
        busy = true
        defer { busy = false }

        dtcStates = Dictionary(
            uniqueKeysWithValues: DTCCategory.allCases.map { ($0, DTCReadState.notRead) }
        )
        dtcStates[.stored] = .reading
        let result = await useCase.readCodes()
        dtcStates = result.states
        log = result.log.text
    }

    func readFreezeFrame(frame: UInt8) async {
        busy = true
        defer { busy = false }

        freezeFrameState = .reading
        let result = await useCase.readFreezeFrame(frame: frame)
        freezeFrameState = result.state
        log = result.log.text
    }

    func dtcCodes(for category: DTCCategory) -> [DiagnosticCode] {
        guard case .success(let codes) = dtcStates[category] ?? .notRead else { return [] }
        return codes
    }

    func dtcStatusText(for category: DTCCategory) -> String {
        switch dtcStates[category] ?? .notRead {
        case .notRead: return "Коды ещё не считаны."
        case .reading: return "Чтение…"
        case .success(let codes):
            return codes.isEmpty ? "Коды не возвращены." : "Кодов: \(codes.count)"
        case .empty: return "Кодов не обнаружено."
        case .unavailable(let reason): return "Нет данных от ECU: \(reason)."
        case .failed(let failure): return "Ошибка чтения: \(failure.localizedDescription)"
        }
    }

    func dtcSourceText(for code: DiagnosticCode) -> String {
        "Источник: \(code.source.displayText); режим: \(code.service.rawValue); код: \(code.code)"
    }

    func freezeFrameStatusText() -> String {
        switch freezeFrameState {
        case .notRead: return "Freeze frame ещё не считывался."
        case .reading: return "Чтение freeze frame…"
        case .noFrame(let frame): return "Кадр \(frame) не содержит сохранённых данных."
        case .success(let snapshot):
            let dtc = snapshot.dtc?.code ?? "—"
            return "Кадр \(snapshot.frame), DTC \(dtc)."
        case .unavailable(let reason): return "Нет данных freeze frame: \(reason)."
        case .failed(let failure): return "Ошибка чтения freeze frame: \(failure.localizedDescription)"
        }
    }

    func freezeFrameParameters() -> [FreezeFrameParameter] {
        guard case .success(let snapshot) = freezeFrameState else { return [] }
        return OBDParameterID.allCases.compactMap { snapshot.parameters[$0] }
    }

    func freezeFrameValueText(for parameter: FreezeFrameParameter) -> String {
        guard let value = parameter.numericValue else {
            switch parameter.read {
            case .notRead: return "—"
            case .success: return "—"
            case .unavailable: return "Н/Д"
            case .failed: return "Ошибка"
            }
        }
        let unit = parameter.unit.map { " \($0)" } ?? ""
        return "\(String(format: "%g", value))\(unit)"
    }

    func freezeFrameAvailabilityText(for parameter: FreezeFrameParameter) -> String {
        switch parameter.availability {
        case .supported: return "подтверждён"
        case .unsupported: return "не поддерживается"
        case .unknown: return "неизвестно"
        case .notRead: return "не читалось"
        case .unavailable(let reason): return reason
        case .failed(let reason): return reason
        }
    }

    private func applyInitialization(_ report: AdapterInitializationReport) {
        applyInitializationState(report.state)
        adapterIdentification = report.adapterIdentification ?? "—"
        protocolBefore = report.protocolBefore ?? "—"
        protocolAfter = report.protocolAfter ?? "—"
        initializationError = report.failure?.description ?? "—"
    }

    private func applyInitializationState(_ state: AdapterInitializationState) {
        initializationState = state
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
        }
    }

    private func resetInitialization() {
        applyInitializationState(.notInitialized)
        adapterIdentification = "—"
        protocolBefore = "—"
        protocolAfter = "—"
        initializationError = "—"
    }

    func displayValue(for reading: PIDParameterReading) -> String {
        switch reading.read {
        case .notRequested: return "—"
        case .value(let decoded): return String(format: "%g", decoded.value)
        case .unavailable: return "Н/Д"
        case .readError: return "Ошибка"
        }
    }

    func availabilityText(for reading: PIDParameterReading) -> String {
        switch reading.availability {
        case .supported: return "подтверждён"
        case .unsupported: return "не поддерживается"
        case .unknown: return "неизвестно"
        case .notDiscovered: return "discovery не выполнялся"
        case .discoveryIncomplete(let failure): return "discovery частичный: \(failure.description)"
        case .unavailable(let reason): return reason
        case .readError(let reason): return reason
        }
    }

    private func applyLiveData(_ snapshot: LiveDataSnapshot) {
        rpm = snapshot.rpm.map(String.init) ?? "Н/Д"
        coolant = snapshot.coolant.map(String.init) ?? "Н/Д"
        speed = snapshot.speed.map(String.init) ?? "Н/Д"
        parameterReadings = snapshot.parameters
    }

    private func applyPIDSupport(_ report: PIDSupportReport) {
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
        let values = report.supportedPIDs.map { String(format: "%02X", $0) }
        pidSupportedPIDs = values.isEmpty ? "—" : values.joined(separator: ", ")
        pidDiscoveryError = report.failure?.description ?? "—"
    }

    private func resetPIDSupport() {
        applyPIDSupport(.notDiscovered)
    }

    private func resetDiagnostics() {
        rpm = "—"
        coolant = "—"
        speed = "—"
        parameterReadings = [:]
        dtcStates = Dictionary(
            uniqueKeysWithValues: DTCCategory.allCases.map { ($0, DTCReadState.notRead) }
        )
        freezeFrameState = .notRead
    }

    private func observe() {
        stateCancellable = useCase.statePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                Task { @MainActor [weak self] in
                    self?.isConnected = state.isConnected
                    self?.statusText = state.status
                }
            }
    }
}
