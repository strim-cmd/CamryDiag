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
                log = "Соединение закрыто."
            } else {
                guard let parsedPort = UInt16(port) else {
                    throw DiagnosticFailure.invalidEndpoint
                }
                let result = try await useCase.connect(host: host, port: parsedPort)
                log = result.text
            }
        } catch {
            resetDiagnostics()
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
