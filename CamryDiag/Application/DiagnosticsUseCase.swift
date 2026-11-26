import Foundation
import Combine

protocol DiagnosticsUseCaseProtocol: Sendable {
    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> { get }

    func connect(host: String, port: UInt16) async throws -> DiagnosticLog
    func disconnect() async
    func refreshLiveData() async throws -> LiveDataResult
    func readCodes() async throws -> DTCResult
}

final class DiagnosticsUseCase: DiagnosticsUseCaseProtocol, @unchecked Sendable {
    private let session: DiagnosticSession

    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> {
        session.statePublisher
    }

    init(session: DiagnosticSession) {
        self.session = session
    }

    func connect(host: String, port: UInt16) async throws -> DiagnosticLog {
        do {
            try await session.connect(host: host, port: port)
            let responses = try await session.initialize()
            return DiagnosticLog(text: responses.joined(separator: "\n"))
        } catch {
            throw mapped(error)
        }
    }

    func disconnect() async {
        await session.disconnect()
    }

    func refreshLiveData() async throws -> LiveDataResult {
        do {
            let rpmResponse = try await session.send(OBDCommand.rpm.rawValue)
            let coolantResponse = try await session.send(OBDCommand.coolant.rawValue)
            let speedResponse = try await session.send(OBDCommand.speed.rawValue)
            let snapshot = LiveDataSnapshot(
                rpm: OBDParser.parseRPM(rpmResponse).map { Int($0) },
                coolant: OBDParser.parseCoolant(coolantResponse),
                speed: OBDParser.parseSpeed(speedResponse)
            )
            let log = DiagnosticLog(text: """
                Данные обновлены.
                \(OBDCommand.rpm.rawValue): \(rpmResponse)
                \(OBDCommand.coolant.rawValue): \(coolantResponse)
                \(OBDCommand.speed.rawValue): \(speedResponse)
                """)
            return LiveDataResult(snapshot: snapshot, log: log)
        } catch {
            throw mapped(error)
        }
    }

    func readCodes() async throws -> DTCResult {
        do {
            let response = try await session.send(OBDCommand.readCodes.rawValue)
            let codes = try OBDParser.parseDTCCodes(response)
            let state: DTCReadState = codes.isEmpty
                ? .empty
                : .codes(codes.map { DiagnosticCode(code: $0) })
            let log = DiagnosticLog(text: "Ответ ECU на запрос \(OBDCommand.readCodes.rawValue):\n\(response)")
            return DTCResult(state: state, log: log)
        } catch {
            throw mapped(error)
        }
    }

    private func mapped(_ error: Error) -> DiagnosticFailure {
        if let failure = error as? DiagnosticFailure { return failure }

        if let error = error as? ELMError {
            switch error {
            case .invalidAddress:
                return .invalidEndpoint
            case .notConnected, .disconnected:
                return .notConnected
            case .commandInProgress, .queueFull, .connectInProgress:
                return .busy
            case .cancelled:
                return .cancelled
            case .timeout(let message), .connectionFailed(let message):
                return .transport(message)
            case .bufferOverflow:
                return .transport(error.localizedDescription)
            case .adapterError(let message):
                return .adapter(message)
            case .noData:
                return .adapter(error.localizedDescription)
            case .unexpectedResponse(let message):
                return .invalidResponse(message)
            case .emptyResponse, .negativeResponse, .multipleResponses, .invalidCommand:
                return .invalidResponse(error.localizedDescription)
            }
        }

        if let error = error as? OBDParseError {
            switch error {
            case .adapterError(let message):
                return .adapter(message)
            case .noData:
                return .adapter(error.localizedDescription)
            case .invalidHex, .incompleteResponse, .multipleResponses, .negativeResponse, .dtcCountMismatch:
                return .invalidResponse(error.localizedDescription)
            }
        }

        return .transport(error.localizedDescription)
    }
}
