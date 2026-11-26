import Foundation
import Combine

protocol DiagnosticsUseCaseProtocol: Sendable {
    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> { get }

    func connect(host: String, port: UInt16) async throws -> AdapterInitializationResult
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

    func connect(host: String, port: UInt16) async throws -> AdapterInitializationResult {
        do {
            try await session.connect(host: host, port: port)
            let report = mapped(try await session.initialize())
            return AdapterInitializationResult(report: report, log: log(from: report))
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

    private func mapped(_ report: ELMInitializationReport) -> AdapterInitializationReport {
        let failure = report.outcome.failure.map { self.mapped($0) }
        let state: AdapterInitializationState
        switch report.outcome {
        case .initialized:
            state = .initialized
        case .partiallyInitialized:
            state = .partiallyInitialized(failure ?? .unknown("partial initialization"))
        case .adapterError:
            state = .adapterError(failure ?? .unknown("adapter initialization error"))
        case .ecuCommunicationUnavailable:
            state = .ecuCommunicationUnavailable(failure ?? .unknown("ECU communication unavailable"))
        }

        return AdapterInitializationReport(
            state: state,
            adapterIdentification: report.adapterIdentification,
            protocolBefore: report.protocolBefore,
            protocolAfter: report.protocolAfter,
            ecuCommunication: mapped(report.ecuCommunication),
            failure: failure,
            transcript: report.transcript.map {
                AdapterTranscriptEntry(command: $0.command, rawResponses: $0.rawResponses)
            },
            startedAt: report.startedAt,
            finishedAt: report.finishedAt
        )
    }

    private func mapped(_ failure: ELMInitializationFailure) -> AdapterInitializationFailure {
        switch failure {
        case .adapterTimeout(let message): return .adapterTimeout(message)
        case .commandTimeout(let message): return .commandTimeout(message)
        case .connectionFailure(let message): return .connectionFailure(message)
        case .adapterRejected(let message): return .adapterRejected(message)
        case .unableToConnect(let message): return .unableToConnect(message)
        case .canError(let message): return .canError(message)
        case .busInitError(let message): return .busInitError(message)
        case .noData: return .noData
        case .malformedResponse(let message): return .malformedResponse(message)
        case .negativeResponse(let message): return .negativeResponse(message)
        case .emptyResponse: return .emptyResponse
        case .multipleResponses(let message): return .multipleResponses(message)
        case .cancellation: return .cancellation
        case .unknown(let message): return .unknown(message)
        }
    }

    private func mapped(_ communication: ELMECUCommunicationResult) -> ECUCommunicationState {
        switch communication {
        case .notChecked: return .notChecked
        case .responded: return .responded
        case .noData: return .noData
        case .negativeResponse: return .negativeResponse
        case .malformed: return .malformed
        case .failed(let failure, _): return .failed(mapped(failure))
        }
    }

    private func log(from report: AdapterInitializationReport) -> DiagnosticLog {
        let lines = report.transcript.map { entry in
            "\(entry.command): \(entry.rawResponses.joined(separator: " | "))"
        }
        return DiagnosticLog(text: lines.joined(separator: "\n"))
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
