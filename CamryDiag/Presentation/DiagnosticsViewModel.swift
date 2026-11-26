import Foundation
import Combine

@MainActor
final class DiagnosticsViewModel: ObservableObject {
    @Published private(set) var isConnected = false
    @Published private(set) var statusText = "Не подключено"
    @Published private(set) var rpm = "—"
    @Published private(set) var coolant = "—"
    @Published private(set) var speed = "—"
    @Published private(set) var dtcState: DTCReadState = .notRead
    @Published private(set) var codes: [String] = []
    @Published private(set) var log = "Готово к подключению."
    @Published private(set) var busy = false
    @Published private(set) var initializationStatus = "Не инициализировано"
    @Published private(set) var adapterIdentification = "—"
    @Published private(set) var protocolBefore = "—"
    @Published private(set) var protocolAfter = "—"
    @Published private(set) var initializationError = "—"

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
                log = "Соединение закрыто."
            } else {
                guard let parsedPort = UInt16(port) else {
                    throw DiagnosticFailure.invalidEndpoint
                }
                initializationState = .initializing
                initializationStatus = "Инициализация…"
                let result = try await useCase.connect(host: host, port: parsedPort)
                applyInitialization(result.report)
                log = result.log.text
            }
        } catch {
            resetDiagnostics()
            let failure = AdapterInitializationFailure.unknown(error.localizedDescription)
            applyInitializationState(.adapterError(failure))
            initializationError = failure.description
            log = error.localizedDescription
        }
    }

    @MainActor
    func refreshLiveData() async {

        busy = true
        defer { busy = false }

        do {
            let result = try await useCase.refreshLiveData()
            rpm = result.snapshot.rpm.map { String($0) } ?? "Н/Д"
            coolant = result.snapshot.coolant.map { String($0) } ?? "Н/Д"
            speed = result.snapshot.speed.map { String($0) } ?? "Н/Д"
            log = result.log.text
        } catch {
            log = error.localizedDescription
        }
    }

    func readCodes() async {
        busy = true
        defer { busy = false }

        do {
            let result = try await useCase.readCodes()
            dtcState = result.state
            if case .codes(let found) = result.state {
                codes = found.map(\.code)
            } else {
                codes = []
            }
            log = result.log.text
        } catch {
            dtcState = .notRead
            codes = []
            log = error.localizedDescription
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

    private func resetDiagnostics() {
        rpm = "—"
        coolant = "—"
        speed = "—"
        dtcState = .notRead
        codes = []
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
