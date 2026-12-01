import Foundation
import Combine

enum ELMError: LocalizedError, Sendable {
    case invalidAddress
    case notConnected
    case commandInProgress
    case queueFull
    case connectInProgress
    case invalidCommand
    case timeout(String)
    case cancelled
    case disconnected
    case bufferOverflow
    case connectionFailed(String)
    case emptyResponse
    case noData(String? = nil)
    case adapterError(String)
    case negativeResponse(String)
    case unexpectedResponse(String)
    case multipleResponses

    var logIdentifier: String {
        switch self {
        case .invalidAddress: return "invalidAddress"
        case .notConnected: return "notConnected"
        case .commandInProgress: return "commandInProgress"
        case .queueFull: return "queueFull"
        case .connectInProgress: return "connectInProgress"
        case .invalidCommand: return "invalidCommand"
        case .timeout: return "timeout"
        case .cancelled: return "cancelled"
        case .disconnected: return "disconnected"
        case .bufferOverflow: return "bufferOverflow"
        case .connectionFailed: return "connectionFailed"
        case .emptyResponse: return "emptyResponse"
        case .noData: return "noData"
        case .adapterError: return "adapterError"
        case .negativeResponse: return "negativeResponse"
        case .unexpectedResponse: return "unexpectedResponse"
        case .multipleResponses: return "multipleResponses"
        }
    }

    var errorDescription: String? {
        switch self {
        case .invalidAddress: return "Укажите локальный адрес адаптера в разрешённой сети."
        case .notConnected: return "Нет подключения к адаптеру."
        case .commandInProgress: return "Предыдущая команда ещё выполняется."
        case .queueFull: return "Очередь команд заполнена."
        case .connectInProgress: return "Подключение уже выполняется."
        case .invalidCommand: return "Недопустимая команда адаптера."
        case .timeout(let message): return message
        case .cancelled: return "Операция отменена."
        case .disconnected: return "Соединение закрыто."
        case .bufferOverflow: return "Ответ адаптера превысил допустимый размер."
        case .connectionFailed(let message): return "Ошибка соединения: \(message)"
        case .emptyResponse: return "Адаптер не вернул ответ."
        case .noData(let message?): return message
        case .noData: return "Адаптер не получил ответа от ECU."
        case .adapterError(let message): return "Ошибка адаптера: \(message)"
        case .negativeResponse(let rawResponse): return "ECU вернул отрицательный ответ: \(rawResponse)"
        case .unexpectedResponse(let message): return "Адаптер вернул неожиданный ответ: \(message)"
        case .multipleResponses: return "Получено несколько ответов ECU: разбор неоднозначен."
        }
    }
}

final class ELM327Client: ObservableObject, @unchecked Sendable {
    static let maxQueuedCommands = 8

    static func canEnqueue(queuedCount: Int) -> Bool {
        queuedCount < maxQueuedCommands
    }

    @Published private(set) var isConnected = false
    @Published private(set) var status = "Не подключено"

    private enum Phase {
        case idle
        case connecting
        case ready
    }

    private struct BufferedResponse {
        let sequence: UInt64
        var text: String
    }

    private struct PendingCommand {
        let id: UInt64
        let sequence: UInt64
        let command: String
        let correlation: DiagnosticCorrelation?
        let continuation: CheckedContinuation<String, Error>
        var timeout: DispatchWorkItem?
        var isSent = false

        init(
            id: UInt64,
            sequence: UInt64,
            command: String,
            correlation: DiagnosticCorrelation?,
            continuation: CheckedContinuation<String, Error>
        ) {
            self.id = id
            self.sequence = sequence
            self.command = command
            self.correlation = correlation
            self.continuation = continuation
        }
    }

    private struct QueuedCommand {
        let id: UInt64
        let expectedGeneration: UInt64
        let payload: Data
        let command: String
        let correlation: DiagnosticCorrelation?
        let continuation: CheckedContinuation<String, Error>
    }

    private let queue = DispatchQueue(label: "CamryDiag.ELM327")
    private let transport: ELMTransport
    private let connectTimeout: TimeInterval
    private let commandTimeout: TimeInterval
    private let logger: DiagnosticEventLogging
    private let maxReceiveBufferBytes = 64 * 1024
    private let maxUnsolicitedFrames = 16
    private let maxRawFrames = 128
    private let allowedCommands: Set<String> = [
        OBDCommand.supportedPIDs.rawValue,
        OBDCommand.supportedPIDs21To40.rawValue,
        OBDCommand.supportedPIDs41To60.rawValue,
        OBDCommand.supportedPIDs61To80.rawValue,
        OBDCommand.supportedPIDs81ToA0.rawValue,
        OBDCommand.supportedPIDsA1ToC0.rawValue,
        OBDCommand.supportedPIDsC1ToE0.rawValue,
        OBDCommand.supportedPIDsE1ToFF.rawValue,
        OBDCommand.rpm.rawValue,
        OBDCommand.coolant.rawValue,
        OBDCommand.speed.rawValue,
        OBDCommand.readCodes.rawValue,
        OBDCommand.readPendingCodes.rawValue,
        OBDCommand.readPermanentCodes.rawValue,
        "ATZ",
        "ATE0",
        "ATL0",
        "ATS0",
        "ATH0",
        "ATSP0",
        "ATI",
        "ATDP"
    ]

    private var phase: Phase = .idle
    private var receiveBuffers: [BufferedResponse] = []
    private var preSendBuffers: [BufferedResponse] = []
    private var unsolicitedFrames: [String] = []
    private var rawFrames: [ELMRawFrame] = []
    private var pending: PendingCommand?
    private var commandQueue: [QueuedCommand] = []
    private var connectContinuation: CheckedContinuation<Void, Error>?
    private var connectWorkItem: DispatchWorkItem?
    private var connectAttemptID: UInt64?
    private var activeConnectionCorrelation: DiagnosticCorrelation?
    private var generation: UInt64 = 0
    private var activeSequence: UInt64 = 0
    private var nextConnectAttemptID: UInt64 = 0
    private var nextCommandID: UInt64 = 0
    private var cancelledConnectAttempts: Set<UInt64> = []
    private var cancelledCommands: Set<UInt64> = []
    private var receiveLoopActive = false

    init(
        transport: ELMTransport,
        connectTimeout: TimeInterval = 10,
        commandTimeout: TimeInterval = 10,
        logger: DiagnosticEventLogging = NoOpDiagnosticEventLogger()
    ) {
        self.transport = transport
        self.connectTimeout = connectTimeout
        self.commandTimeout = commandTimeout
        self.logger = logger
    }

    private func recordLog(
        category: DiagnosticLogCategory,
        severity: DiagnosticLogSeverity,
        name: String,
        message: String,
        sessionIdentifier: String? = nil,
        operationIdentifier: String? = nil,
        commandIdentifier: String? = nil,
        correlation: DiagnosticCorrelation? = nil,
        metadata: [String: String] = [:],
        rawRequest: String? = nil,
        rawResponse: String? = nil,
        errorClass: DiagnosticLogErrorClass? = nil
    ) {
        let resolvedCorrelation = correlation ?? activeConnectionCorrelation
        logger.record(
            DiagnosticLogEvent(
                category: category,
                severity: severity,
                name: name,
                sessionIdentifier: resolvedCorrelation?.sessionIdentifier ?? sessionIdentifier,
                operationIdentifier: resolvedCorrelation?.operationIdentifier ?? operationIdentifier,
                commandIdentifier: resolvedCorrelation?.commandIdentifier ?? commandIdentifier,
                message: message,
                metadata: metadata,
                rawRequest: rawRequest,
                rawResponse: rawResponse,
                errorClass: errorClass
            )
        )
    }

    private static func logErrorClass(for error: ELMError) -> DiagnosticLogErrorClass {
        switch error {
        case .timeout: return .timeout
        case .cancelled: return .cancellation
        case .adapterError, .connectionFailed, .bufferOverflow, .notConnected, .disconnected: return .transport
        case .negativeResponse, .unexpectedResponse, .multipleResponses, .noData, .emptyResponse: return .protocolError
        case .invalidAddress, .invalidCommand, .commandInProgress, .queueFull, .connectInProgress: return .protocolError
        }
    }

    func connect(host: String, port: UInt16, correlation: DiagnosticCorrelation? = nil) async throws {
        guard ELMEndpointValidator.isAllowed(host: host) else {
            recordLog(
                category: .connection,
                severity: .warning,
                name: "connectionAttemptRejected",
                message: "Адрес адаптера отклонён проверкой локальной сети.",
                correlation: correlation,
                errorClass: .protocolError
            )
            throw ELMError.invalidAddress
        }

        let (attemptID, expectedGeneration) = queue.sync { () -> (UInt64, UInt64) in
            self.nextConnectAttemptID += 1
            return (self.nextConnectAttemptID, self.generation)
        }

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                queue.async { [self] in
                    self.beginConnectLocked(
                        attemptID: attemptID,
                        expectedGeneration: expectedGeneration,
                        host: host,
                        port: port,
                        correlation: correlation,
                        continuation: continuation
                    )
                }
            }
        } onCancel: { [weak self] in
            guard let self else { return }
            self.queue.async { [self] in
                self.cancelConnectLocked(attemptID: attemptID)
            }
        }
    }

    func disconnect(correlation: DiagnosticCorrelation? = nil) async {
        recordLog(
            category: .connection,
            severity: .info,
            name: "connectionDisconnectRequested",
            message: "Запрошено закрытие соединения с адаптером.",
            correlation: correlation ?? activeConnectionCorrelation
        )
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async { [weak self] in
                guard let self else {
                    continuation.resume()
                    return
                }
                self.teardownLocked(
                    error: .disconnected,
                    status: "Не подключено",
                    correlation: correlation ?? self.activeConnectionCorrelation
                )
                continuation.resume()
            }
        }
    }

    func send(_ command: String, correlation: DiagnosticCorrelation? = nil) async throws -> String {
        guard !command.isEmpty,
              allowedCommands.contains(command) || FreezeFrameCommand.isAllowed(command),
              command.unicodeScalars.allSatisfy({ $0.value < 0x80 && $0.value != 0x0D && $0.value != 0x0A }),
              let payload = (command + "\r").data(using: .ascii) else {
            recordLog(
                category: .elm327,
                severity: .warning,
                name: "commandRejected",
                message: "Команда отклонена локальной проверкой разрешённых команд.",
                correlation: correlation,
                rawRequest: command,
                errorClass: .protocolError
            )
            throw ELMError.invalidCommand
        }

        let (commandID, expectedGeneration) = queue.sync { () -> (UInt64, UInt64) in
            self.nextCommandID += 1
            return (self.nextCommandID, self.generation)
        }

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
                queue.async { [self] in
                    self.beginSendLocked(
                        id: commandID,
                        expectedGeneration: expectedGeneration,
                        payload: payload,
                        command: command,
                        correlation: correlation,
                        continuation: continuation
                    )
                }
            }
        } onCancel: { [weak self] in
            guard let self else { return }
            self.queue.async { [self] in
                self.cancelCommandLocked(id: commandID)
            }
        }
    }

    func initialize(correlation: DiagnosticCorrelation? = nil) async -> ELMInitializationReport {
        _ = takeRawFrames()
        let startedAt = Date()
        let operationID = correlation?.operationIdentifier ?? "init-\(UUID().uuidString)"
        recordLog(
            category: .elm327,
            severity: .info,
            name: "initializationStarted",
            message: "Начата разрешённая последовательность инициализации ELM327.",
            correlation: correlation,
            metadata: ["atCommandCount": "8", "probe": OBDCommand.supportedPIDs.rawValue]
        )
        var steps: [ELMInitializationStep] = []
        var transcript: [ELMTranscriptEntry] = []
        var adapterIdentification: String?
        var protocolBefore: String?
        var protocolAfter: String?
        var rawObdResponse: String?
        var ecuCommunication: ELMECUCommunicationResult = .notChecked

        let atCommands = ["ATZ", "ATE0", "ATL0", "ATS0", "ATH0", "ATSP0", "ATI", "ATDP"]
        for command in atCommands {
            let execution = await runInitializationCommand(
                command,
                correlation: correlation?.withCommandIdentifier("init-\(command)-\(UUID().uuidString)")
            )
            append(execution, command: command, to: &steps, and: &transcript)

            switch execution.result {
            case .success(let response):
                let value = DiagnosticLogSanitizer.text(Self.cleanedResponse(response))
                if command == "ATI" {
                    adapterIdentification = value.isEmpty ? nil : value
                    recordLog(
                        category: .elm327,
                        severity: .info,
                        name: "adapterIdentification",
                        message: value.isEmpty ? "Адаптер не сообщил идентификацию." : "Идентификация адаптера получена.",
                        operationIdentifier: operationID,
                        commandIdentifier: command,
                        correlation: correlation,
                        metadata: ["identified": value.isEmpty ? "false" : "true"]
                    )
                }
                if command == "ATDP" {
                    protocolBefore = value.isEmpty ? nil : value
                    recordLog(
                        category: .elm327,
                        severity: .info,
                        name: "protocolBeforeProbe",
                        message: value.isEmpty ? "Протокол до запроса не сообщён." : "Протокол до запроса получен.",
                        operationIdentifier: operationID,
                        commandIdentifier: command,
                        correlation: correlation
                    )
                }
            case .failure(let failure):
                recordLog(
                    category: .elm327,
                    severity: .error,
                    name: "initializationCommandFailed",
                    message: DiagnosticLogSanitizer.text("Команда \(command) завершилась ошибкой: \(failure.description)."),
                    operationIdentifier: operationID,
                    commandIdentifier: command,
                    correlation: correlation,
                    errorClass: .adapter
                )
                return makeReport(
                    outcome: .adapterError(failure),
                    adapterIdentification: adapterIdentification,
                    protocolBefore: protocolBefore,
                    protocolAfter: protocolAfter,
                    ecuCommunication: ecuCommunication,
                    steps: steps,
                    rawObdResponse: rawObdResponse,
                    transcript: transcript,
                    startedAt: startedAt
                )
            }
        }

        let obdExecution = await runInitializationCommand(
            OBDCommand.supportedPIDs.rawValue,
            correlation: correlation?.withCommandIdentifier("init-\(OBDCommand.supportedPIDs.rawValue)-\(UUID().uuidString)")
        )
        append(
            obdExecution,
            command: OBDCommand.supportedPIDs.rawValue,
            to: &steps,
            and: &transcript
        )

        switch obdExecution.result {
        case .success(let response):
            let probe = OBDParser.classifySupportedPIDProbe(response)
            rawObdResponse = probe.rawResponse
            recordLog(
                category: .obd,
                severity: probe.classification == .valid ? .info : .warning,
                name: "ecuCommunicationClassified",
                message: "Результат проверки связи с ECU: \(probe.classification.logIdentifier).",
                operationIdentifier: operationID,
                commandIdentifier: OBDCommand.supportedPIDs.rawValue,
                correlation: correlation,
                metadata: ["classification": probe.classification.logIdentifier],
                rawResponse: probe.rawResponse
            )
            switch probe.classification {
            case .valid:
                ecuCommunication = .responded(rawResponse: probe.rawResponse)
            case .noData:
                ecuCommunication = .noData(rawResponse: probe.rawResponse)
            case .negativeResponse:
                ecuCommunication = .negativeResponse(rawResponse: probe.rawResponse)
            case .malformedResponse, .emptyResponse, .multipleResponses:
                ecuCommunication = .malformed(rawResponse: probe.rawResponse)
            }
        case .failure(let failure):
            rawObdResponse = obdExecution.rawResponses.last
            ecuCommunication = .failed(failure, rawResponse: rawObdResponse)
            recordLog(
                category: .obd,
                severity: .error,
                name: "ecuProbeFailed",
                message: DiagnosticLogSanitizer.text("Проверка связи с ECU завершилась ошибкой: \(failure.description)."),
                operationIdentifier: operationID,
                commandIdentifier: OBDCommand.supportedPIDs.rawValue,
                correlation: correlation,
                rawResponse: rawObdResponse,
                errorClass: .protocolError
            )
            if failure.isFatal {
                return makeReport(
                    outcome: .adapterError(failure),
                    adapterIdentification: adapterIdentification,
                    protocolBefore: protocolBefore,
                    protocolAfter: protocolAfter,
                    ecuCommunication: ecuCommunication,
                    steps: steps,
                    rawObdResponse: rawObdResponse,
                    transcript: transcript,
                    startedAt: startedAt
                )
            }
        }

        let protocolExecution = await runInitializationCommand(
            "ATDP",
            correlation: correlation?.withCommandIdentifier("init-ATDP-\(UUID().uuidString)")
        )
        append(protocolExecution, command: "ATDP", to: &steps, and: &transcript)
        switch protocolExecution.result {
        case .success(let response):
            let value = DiagnosticLogSanitizer.text(Self.cleanedResponse(response))
            protocolAfter = value.isEmpty ? nil : value
            recordLog(
                category: .elm327,
                severity: .info,
                name: "protocolAfterProbe",
                message: value.isEmpty ? "Протокол после запроса не сообщён." : "Протокол после запроса получен.",
                operationIdentifier: operationID,
                commandIdentifier: "ATDP",
                correlation: correlation
            )
        case .failure(let failure):
            recordLog(
                category: .elm327,
                severity: .error,
                name: "initializationCommandFailed",
                message: DiagnosticLogSanitizer.text("Команда ATDP завершилась ошибкой: \(failure.description)."),
                operationIdentifier: operationID,
                commandIdentifier: "ATDP",
                correlation: correlation,
                errorClass: .adapter
            )
            return makeReport(
                outcome: .partiallyInitialized(failure),
                adapterIdentification: adapterIdentification,
                protocolBefore: protocolBefore,
                protocolAfter: protocolAfter,
                ecuCommunication: ecuCommunication,
                steps: steps,
                rawObdResponse: rawObdResponse,
                transcript: transcript,
                startedAt: startedAt
            )
        }

        let outcome: ELMInitializationOutcome
        if let ecuFailure = Self.failure(for: ecuCommunication) {
            outcome = .ecuCommunicationUnavailable(ecuFailure)
        } else {
            outcome = .initialized
        }

        recordLog(
            category: .elm327,
            severity: outcome == .initialized ? .info : .warning,
            name: "initializationCompleted",
            message: "Инициализация завершена: \(outcome.logIdentifier).",
            operationIdentifier: operationID,
            correlation: correlation,
            metadata: [
                "outcome": outcome.logIdentifier,
                "steps": "\(steps.count)",
                "durationMs": "\(Int(Date().timeIntervalSince(startedAt) * 1000))"
            ]
        )
        return makeReport(
            outcome: outcome,
            adapterIdentification: adapterIdentification,
            protocolBefore: protocolBefore,
            protocolAfter: protocolAfter,
            ecuCommunication: ecuCommunication,
            steps: steps,
            rawObdResponse: rawObdResponse,
            transcript: transcript,
            startedAt: startedAt
        )
    }

    func takeRawFrames() -> [ELMRawFrame] {
        queue.sync {
            let frames = rawFrames
            rawFrames.removeAll()
            return frames
        }
    }

    func takeUnsolicitedFrames() -> [String] {
        queue.sync {
            let frames = unsolicitedFrames
            unsolicitedFrames.removeAll()
            return frames
        }
    }

    private func runInitializationCommand(
        _ command: String,
        correlation: DiagnosticCorrelation? = nil
    ) async -> (rawResponses: [String], result: Result<String, ELMInitializationFailure>) {
        _ = takeRawFrames()
        do {
            let response = try await send(command, correlation: correlation)
            var rawResponses = takeRawFrames().map(\.text)
            if rawResponses.isEmpty {
                rawResponses.append(response)
            }
            return (rawResponses, .success(response))
        } catch {
            return (
                takeRawFrames().map(\.text),
                .failure(ELMInitializationFailureMapper.failure(from: error))
            )
        }
    }

    private func append(
        _ execution: (rawResponses: [String], result: Result<String, ELMInitializationFailure>),
        command: String,
        to steps: inout [ELMInitializationStep],
        and transcript: inout [ELMTranscriptEntry]
    ) {
        let stepResult: ELMInitializationStepResult
        switch execution.result {
        case .success:
            stepResult = .succeeded
        case .failure(let failure):
            stepResult = .failed(failure)
        }
        steps.append(
            ELMInitializationStep(
                command: command,
                rawResponses: execution.rawResponses,
                result: stepResult
            )
        )
        transcript.append(
            ELMTranscriptEntry(command: command, rawResponses: execution.rawResponses)
        )
    }

    private static func cleanedResponse(_ response: String) -> String {
        response
            .replacingOccurrences(of: ">", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func failure(for ecu: ELMECUCommunicationResult) -> ELMInitializationFailure? {
        switch ecu {
        case .notChecked, .responded:
            return nil
        case .noData:
            return .noData
        case .negativeResponse(let rawResponse):
            return .negativeResponse(rawResponse ?? "7F")
        case .malformed:
            return .malformedResponse("Некорректный ответ 0100")
        case .failed(let failure, _):
            return failure
        }
    }

    private func makeReport(
        outcome: ELMInitializationOutcome,
        adapterIdentification: String?,
        protocolBefore: String?,
        protocolAfter: String?,
        ecuCommunication: ELMECUCommunicationResult,
        steps: [ELMInitializationStep],
        rawObdResponse: String?,
        transcript: [ELMTranscriptEntry],
        startedAt: Date
    ) -> ELMInitializationReport {
        ELMInitializationReport(
            outcome: outcome,
            adapterIdentification: adapterIdentification,
            protocolBefore: protocolBefore,
            protocolAfter: protocolAfter,
            ecuCommunication: ecuCommunication,
            steps: steps,
            rawObdResponse: rawObdResponse,
            transcript: transcript,
            startedAt: startedAt,
            finishedAt: Date()
        )
    }

    func queuedCommandCount() -> Int {
        queue.sync { commandQueue.count }
    }

    private func beginConnectLocked(
        attemptID: UInt64,
        expectedGeneration: UInt64,
        host: String,
        port: UInt16,
        correlation: DiagnosticCorrelation?,
        continuation: CheckedContinuation<Void, Error>
    ) {
        let sessionID = "generation-\(expectedGeneration)"
        let operationID = "connect-\(attemptID)"
        let effectiveCorrelation = correlation ?? DiagnosticCorrelation(
            sessionIdentifier: sessionID,
            operationIdentifier: operationID
        )
        activeConnectionCorrelation = effectiveCorrelation
        recordLog(
            category: .connection,
            severity: .info,
            name: "connectionAttemptStarted",
            message: "Начата попытка подключения к настроенному адаптеру.",
            sessionIdentifier: sessionID,
            operationIdentifier: operationID,
            correlation: effectiveCorrelation,
            metadata: ["endpointKind": "configured"]
        )

        if cancelledConnectAttempts.remove(attemptID) != nil {
            recordLog(
                category: .connection,
                severity: .warning,
                name: "connectionAttemptCancelled",
                message: "Попытка подключения отменена до начала.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                errorClass: .cancellation
            )
            continuation.resume(throwing: ELMError.cancelled)
            return
        }

        if phase == .connecting {
            recordLog(
                category: .connection,
                severity: .warning,
                name: "connectionAttemptRejected",
                message: "Подключение уже выполняется.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                errorClass: .protocolError
            )
            continuation.resume(throwing: ELMError.connectInProgress)
            return
        }

        guard generation == expectedGeneration else {
            recordLog(
                category: .connection,
                severity: .warning,
                name: "connectionAttemptRejected",
                message: "Попытка подключения устарела из-за смены генерации.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                errorClass: .cancellation
            )
            continuation.resume(throwing: ELMError.disconnected)
            return
        }

        if phase == .ready {
            recordLog(
                category: .connection,
                severity: .info,
                name: "connectionReplaced",
                message: "Существующее соединение закрыто перед новой попыткой.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID
            )
            teardownLocked(error: .disconnected, status: "Не подключено")
        }

        let previousGeneration = generation
        generation += 1
        let currentGeneration = generation
        recordLog(
            category: .connection,
            severity: .debug,
            name: "sessionGenerationAdvanced",
            message: "Генерация сессии увеличена перед подключением.",
            sessionIdentifier: "generation-\(currentGeneration)",
            operationIdentifier: operationID,
            metadata: ["from": "\(previousGeneration)", "to": "\(currentGeneration)"]
        )
        phase = .connecting
        connectAttemptID = attemptID
        connectContinuation = continuation
        receiveBuffers.removeAll()
        preSendBuffers.removeAll()
        unsolicitedFrames.removeAll()
        rawFrames.removeAll()
        activeSequence = 0
        publish(isConnected: false, status: "Подключение…")

        let workItem = DispatchWorkItem { [weak self] in
            self?.queue.async { [weak self] in
                guard let self else { return }
                guard self.generation == currentGeneration,
                      self.connectAttemptID == attemptID else { return }
                let error = ELMError.timeout("Подключение к адаптеру не завершилось за \(Int(self.connectTimeout)) с.")
                self.failConnectLocked(error: error)
            }
        }
        connectWorkItem = workItem
        queue.asyncAfter(deadline: .now() + connectTimeout, execute: workItem)

        transport.connect(host: host, port: port, queue: queue) { [weak self] event in
            guard let self else { return }
            self.handleTransportEventLocked(
                event,
                attemptID: attemptID,
                generation: currentGeneration
            )
        }
    }

    private func handleTransportEventLocked(
        _ event: ELMTransportEvent,
        attemptID: UInt64,
        generation currentGeneration: UInt64
    ) {
        guard generation == currentGeneration else { return }

        switch event {
        case .ready:
            guard connectAttemptID == attemptID, phase == .connecting else { return }
            connectWorkItem?.cancel()
            connectWorkItem = nil
            phase = .ready
            recordLog(
                category: .connection,
                severity: .info,
                name: "connectionEstablished",
                message: "TCP-соединение с адаптером установлено.",
                sessionIdentifier: "generation-\(currentGeneration)",
                operationIdentifier: "connect-\(attemptID)"
            )
            publish(isConnected: true, status: "Соединение установлено")
            resumeConnectLocked(attemptID, .success(()))
            startReceiveLocked(generation: currentGeneration)
        case .waiting(let message):
            guard phase == .connecting else { return }
            recordLog(
                category: .connection,
                severity: .info,
                name: "connectionWaiting",
                message: DiagnosticLogSanitizer.text("Ожидание сети: \(message)"),
                sessionIdentifier: "generation-\(currentGeneration)",
                operationIdentifier: "connect-\(attemptID)"
            )
            publish(isConnected: false, status: DiagnosticLogSanitizer.text("Ожидание сети: \(message)"))
        case .failed(let failure):
            let error = mapTransportFailure(failure)
            recordLog(
                category: .connection,
                severity: .error,
                name: "transportFailure",
                message: DiagnosticLogSanitizer.text("Транспорт сообщил об ошибке: \(failure.localizedDescription)."),
                sessionIdentifier: "generation-\(currentGeneration)",
                operationIdentifier: "connect-\(attemptID)",
                errorClass: Self.logErrorClass(for: error)
            )
            if phase == .connecting {
                failConnectLocked(error: error)
            } else {
                handleTransportFailureLocked(error: error, generation: currentGeneration)
            }
        case .cancelled:
            recordLog(
                category: .connection,
                severity: .warning,
                name: "transportCancelled",
                message: "Транспорт отменил операцию.",
                sessionIdentifier: "generation-\(currentGeneration)",
                operationIdentifier: "connect-\(attemptID)",
                errorClass: .cancellation
            )
            if phase == .connecting {
                failConnectLocked(error: .cancelled)
            } else {
                handleTransportFailureLocked(
                    error: .disconnected,
                    generation: currentGeneration,
                    status: ELMError.disconnected.localizedDescription
                )
            }
        }
    }

    private func failConnectLocked(error: ELMError) {
        guard let attemptID = connectAttemptID else { return }
        recordLog(
            category: .connection,
            severity: .error,
            name: "connectionFailed",
            message: DiagnosticLogSanitizer.text("Подключение не удалось: \(error.localizedDescription)"),
            sessionIdentifier: "generation-\(generation)",
            operationIdentifier: "connect-\(attemptID)",
            errorClass: Self.logErrorClass(for: error)
        )
        resumeConnectLocked(attemptID, .failure(error))
        teardownLocked(error: error, status: DiagnosticLogSanitizer.errorDescription(error))
    }

    private func cancelConnectLocked(attemptID: UInt64) {
        cancelledConnectAttempts.insert(attemptID)
        guard connectAttemptID == attemptID else { return }
        failConnectLocked(error: .cancelled)
    }

    private func resumeConnectLocked(_ attemptID: UInt64, _ result: Result<Void, Error>) {
        guard connectAttemptID == attemptID, let continuation = connectContinuation else { return }
        connectContinuation = nil
        connectAttemptID = nil
        cancelledConnectAttempts.remove(attemptID)
        connectWorkItem?.cancel()
        connectWorkItem = nil
        switch result {
        case .success:
            continuation.resume()
        case .failure(let error):
            continuation.resume(throwing: error)
        }
    }

    private func beginSendLocked(
        id: UInt64,
        expectedGeneration: UInt64,
        payload: Data,
        command: String,
        correlation: DiagnosticCorrelation?,
        continuation: CheckedContinuation<String, Error>
    ) {
        let sessionID = "generation-\(expectedGeneration)"
        let operationID = correlation?.operationIdentifier ?? "send-\(id)"
        let commandID = correlation?.commandIdentifier ?? "cmd-\(id)"
        let effectiveCorrelation = correlation ?? DiagnosticCorrelation(
            sessionIdentifier: sessionID,
            operationIdentifier: operationID,
            commandIdentifier: commandID
        )
        if cancelledCommands.remove(id) != nil {
            recordLog(
                category: .elm327,
                severity: .warning,
                name: "commandCancelled",
                message: "Команда отменена до постановки в очередь.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                commandIdentifier: commandID,
                correlation: effectiveCorrelation,
                rawRequest: command,
                errorClass: .cancellation
            )
            continuation.resume(throwing: ELMError.cancelled)
            return
        }

        guard generation == expectedGeneration else {
            recordLog(
                category: .elm327,
                severity: .warning,
                name: "commandRejected",
                message: "Команда отклонена из-за смены генерации сессии.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                commandIdentifier: commandID,
                correlation: effectiveCorrelation,
                rawRequest: command,
                errorClass: .cancellation
            )
            continuation.resume(throwing: ELMError.disconnected)
            return
        }

        guard phase == .ready else {
            recordLog(
                category: .elm327,
                severity: .warning,
                name: "commandRejected",
                message: "Команда отклонена: соединение не готово.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                commandIdentifier: commandID,
                correlation: effectiveCorrelation,
                rawRequest: command,
                errorClass: .transport
            )
            continuation.resume(throwing: ELMError.notConnected)
            return
        }

        guard Self.canEnqueue(queuedCount: commandQueue.count) else {
            recordLog(
                category: .elm327,
                severity: .warning,
                name: "commandRejected",
                message: "Очередь команд заполнена.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                commandIdentifier: commandID,
                correlation: effectiveCorrelation,
                metadata: ["queued": "\(commandQueue.count)"],
                rawRequest: command,
                errorClass: .protocolError
            )
            continuation.resume(throwing: ELMError.queueFull)
            return
        }

        let queued = QueuedCommand(
            id: id,
            expectedGeneration: expectedGeneration,
            payload: payload,
            command: command,
            correlation: effectiveCorrelation,
            continuation: continuation
        )

        if pending != nil {
            recordLog(
                category: .elm327,
                severity: .debug,
                name: "commandQueued",
                message: "Команда поставлена в последовательную очередь.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                commandIdentifier: commandID,
                correlation: effectiveCorrelation,
                metadata: ["queued": "\(commandQueue.count + 1)"],
                rawRequest: command
            )
            commandQueue.append(queued)
            return
        }

        startCommandLocked(queued)
    }

    private func startNextCommandLocked() {
        guard pending == nil, !commandQueue.isEmpty else { return }
        let queued = commandQueue.removeFirst()
        startCommandLocked(queued)
    }

    private func startCommandLocked(_ queued: QueuedCommand) {
        let sessionID = "generation-\(queued.expectedGeneration)"
        let operationID = queued.correlation?.operationIdentifier ?? "send-\(queued.id)"
        let commandID = queued.correlation?.commandIdentifier ?? "cmd-\(queued.id)"
        let effectiveCorrelation = queued.correlation ?? DiagnosticCorrelation(
            sessionIdentifier: sessionID,
            operationIdentifier: operationID,
            commandIdentifier: commandID
        )
        if cancelledCommands.remove(queued.id) != nil {
            recordLog(
                category: .elm327,
                severity: .warning,
                name: "commandCancelled",
                message: "Команда отменена перед отправкой.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                commandIdentifier: commandID,
                correlation: effectiveCorrelation,
                rawRequest: queued.command,
                errorClass: .cancellation
            )
            queued.continuation.resume(throwing: ELMError.cancelled)
            startNextCommandLocked()
            return
        }

        guard generation == queued.expectedGeneration else {
            recordLog(
                category: .elm327,
                severity: .debug,
                name: "staleCommandRejected",
                message: "Команда отклонена как устаревшая после смены сессии.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                commandIdentifier: commandID,
                correlation: effectiveCorrelation,
                rawRequest: queued.command,
                errorClass: .cancellation
            )
            queued.continuation.resume(throwing: ELMError.disconnected)
            startNextCommandLocked()
            return
        }

        guard phase == .ready else {
            recordLog(
                category: .elm327,
                severity: .warning,
                name: "commandRejected",
                message: "Команда отклонена: соединение закрыто.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                commandIdentifier: commandID,
                correlation: effectiveCorrelation,
                rawRequest: queued.command,
                errorClass: .transport
            )
            queued.continuation.resume(throwing: ELMError.notConnected)
            startNextCommandLocked()
            return
        }

        recordLog(
            category: .elm327,
            severity: .info,
            name: "commandTransmitted",
            message: "Разрешённая команда ELM327 отправлена.",
            sessionIdentifier: sessionID,
            operationIdentifier: operationID,
            commandIdentifier: commandID,
            correlation: effectiveCorrelation,
            metadata: ["generation": "\(queued.expectedGeneration)"],
            rawRequest: queued.command
        )
        preSendBuffers.removeAll()
        pending = PendingCommand(
            id: queued.id,
            sequence: activeSequence + 1,
            command: queued.command,
            correlation: queued.correlation,
            continuation: queued.continuation
        )
        sweepOrphanedBufferTailsLocked(includingActive: true)
        let currentGeneration = generation

        let workItem = DispatchWorkItem { [weak self] in
            self?.queue.async { [weak self] in
                guard let self else { return }
                guard self.generation == currentGeneration,
                      self.pending?.id == queued.id else { return }
                let error = ELMError.timeout("Команда \(queued.command) не получила ответ за \(Int(self.commandTimeout)) с.")
                self.recordLog(
                    category: .elm327,
                    severity: .error,
                    name: "commandTimeout",
                    message: DiagnosticLogSanitizer.text(error.localizedDescription),
                    sessionIdentifier: "generation-\(currentGeneration)",
                    operationIdentifier: "send-\(queued.id)",
                    commandIdentifier: "cmd-\(queued.id)",
                    correlation: queued.correlation,
                    rawRequest: queued.command,
                    errorClass: .timeout
                )
                self.resumeCommandLocked(id: queued.id, .failure(error), startNext: false)
                self.teardownLocked(error: error, status: DiagnosticLogSanitizer.errorDescription(error))
            }
        }
        pending?.timeout = workItem
        queue.asyncAfter(deadline: .now() + commandTimeout, execute: workItem)

        transport.send(queued.payload, queue: queue) { [weak self] result in
            guard let self else { return }
            guard self.generation == currentGeneration,
                  self.pending?.id == queued.id else { return }
            switch result {
            case .failure(let failure):
                let error = self.mapTransportFailure(failure)
                self.recordLog(
                    category: .elm327,
                    severity: .error,
                    name: "commandTransportFailure",
                    message: DiagnosticLogSanitizer.text("Не удалось отправить команду: \(failure.localizedDescription)."),
                    sessionIdentifier: "generation-\(currentGeneration)",
                    operationIdentifier: "send-\(queued.id)",
                    commandIdentifier: "cmd-\(queued.id)",
                    correlation: queued.correlation,
                    rawRequest: queued.command,
                    errorClass: Self.logErrorClass(for: error)
                )
                self.resumeCommandLocked(id: queued.id, .failure(error), startNext: false)
                self.teardownLocked(error: error, status: DiagnosticLogSanitizer.errorDescription(error))
            case .success:
                guard var sentCommand = self.pending, sentCommand.id == queued.id else { return }
                sentCommand.isSent = true
                self.pending = sentCommand
                self.activeSequence = sentCommand.sequence
                self.promotePreSendBuffersLocked()
                self.processBufferedResponsesLocked()
            }
        }
    }

    private func cancelCommandLocked(id: UInt64) {
        cancelledCommands.insert(id)
        recordLog(
            category: .elm327,
            severity: .warning,
            name: "commandCancellationRequested",
            message: "Запрошена отмена команды.",
            sessionIdentifier: "generation-\(generation)",
            operationIdentifier: "send-\(id)",
            commandIdentifier: "cmd-\(id)",
            errorClass: .cancellation
        )

        if let command = pending, command.id == id {
            resumeCommandLocked(id: id, .failure(ELMError.cancelled), startNext: false)
            teardownLocked(error: .cancelled, status: "Операция отменена.")
            return
        }

        if let index = commandQueue.firstIndex(where: { $0.id == id }) {
            let queued = commandQueue.remove(at: index)
            queued.continuation.resume(throwing: ELMError.cancelled)
        }
    }

    private func startReceiveLocked(generation currentGeneration: UInt64) {
        guard !receiveLoopActive else { return }
        receiveLoopActive = true
        receiveNextLocked(generation: currentGeneration)
    }

    private func receiveNextLocked(generation currentGeneration: UInt64) {
        guard receiveLoopActive, generation == currentGeneration else { return }

        transport.receive(maximumLength: 4096, queue: queue) { [weak self] event in
            guard let self else { return }
            guard self.receiveLoopActive,
                  self.generation == currentGeneration else { return }

            switch event {
            case .data(let data):
                guard let chunk = self.decodeAdapterData(data, generation: currentGeneration) else {
                    let failure = ELMError.connectionFailed("Не удалось декодировать ответ адаптера.")
                    self.handleTransportFailureLocked(
                        error: failure,
                        generation: currentGeneration,
                        status: DiagnosticLogSanitizer.errorDescription(failure)
                    )
                    return
                }
                self.appendLocked(chunk, generation: currentGeneration)
            case .closed(let finalData):
                if let finalData {
                    guard let chunk = self.decodeAdapterData(finalData, generation: currentGeneration) else {
                        let failure = ELMError.connectionFailed("Не удалось декодировать ответ адаптера.")
                        self.handleTransportFailureLocked(
                            error: failure,
                            generation: currentGeneration,
                            status: DiagnosticLogSanitizer.errorDescription(failure)
                        )
                        return
                    }
                    self.appendLocked(chunk, generation: currentGeneration)
                }
                let failure = ELMError.connectionFailed("Соединение закрыто адаптером.")
                self.recordLog(
                    category: .connection,
                    severity: .error,
                    name: "connectionClosedByAdapter",
                    message: DiagnosticLogSanitizer.text(failure.localizedDescription),
                    sessionIdentifier: "generation-\(currentGeneration)",
                    errorClass: .transport
                )
                self.handleTransportFailureLocked(
                    error: failure,
                    generation: currentGeneration,
                    status: DiagnosticLogSanitizer.errorDescription(failure)
                )
                return
            case .failed(let failure):
                self.handleTransportFailureLocked(
                    error: self.mapTransportFailure(failure),
                    generation: currentGeneration
                )
                return
            }

            self.receiveNextLocked(generation: currentGeneration)
        }
    }

    private func decodeAdapterData(_ data: Data, generation currentGeneration: UInt64) -> String? {
        let bytes = [UInt8](data)
        let nonASCIIBytes = bytes.filter { $0 > 0x7F }
        guard !nonASCIIBytes.isEmpty else {
            return String(data: data, encoding: .ascii)
        }

        let isAdapterResetResponse = pending?.command == "ATZ"
        let previewBytes = Array(bytes.prefix(64))
        let hexPreview = previewBytes
            .map { String(format: "%02X", Int($0)) }
            .joined(separator: " ")

        recordLog(
            category: .elm327,
            severity: isAdapterResetResponse ? .warning : .error,
            name: isAdapterResetResponse ? "receiveNonASCIIBytesDuringReset" : "receiveDecodeFailure",
            message: isAdapterResetResponse
                ? "Ответ ATZ содержит байты вне ASCII; исходные байты сохранены в hex, текстовый поток продолжен."
                : "Ответ адаптера содержит байты вне ASCII.",
            sessionIdentifier: "generation-\(currentGeneration)",
            commandIdentifier: pending.map { "cmd-\($0.id)" },
            metadata: [
                "byteCount": String(bytes.count),
                "nonASCIIByteCount": String(nonASCIIBytes.count),
                "hexPreviewTruncated": String(bytes.count > previewBytes.count),
                "command": pending?.command ?? ""
            ],
            rawResponse: hexPreview,
            errorClass: isAdapterResetResponse ? .protocolError : .transport
        )

        guard isAdapterResetResponse else { return nil }
        let asciiBytes = bytes.filter { $0 <= 0x7F }
        return String(bytes: asciiBytes, encoding: .ascii)
    }

    private func appendLocked(_ chunk: String, generation currentGeneration: UInt64) {
        let bufferedBytes = receiveBuffers.reduce(0) { $0 + $1.text.utf8.count }
            + preSendBuffers.reduce(0) { $0 + $1.text.utf8.count }
        guard !ELMFraming.exceedsLimit(
            currentBytes: bufferedBytes,
            chunkBytes: chunk.utf8.count,
            limit: maxReceiveBufferBytes
        ) else {
            handleTransportFailureLocked(
                error: .bufferOverflow,
                generation: currentGeneration,
                status: ELMError.bufferOverflow.localizedDescription
            )
            return
        }

        if let command = pending, !command.isSent {
            if let index = preSendBuffers.firstIndex(where: { $0.sequence == command.sequence }) {
                preSendBuffers[index].text += chunk
            } else {
                preSendBuffers.append(BufferedResponse(sequence: command.sequence, text: chunk))
            }
        } else if let index = receiveBuffers.firstIndex(where: { $0.sequence == activeSequence }) {
            receiveBuffers[index].text += chunk
        } else {
            receiveBuffers.append(BufferedResponse(sequence: activeSequence, text: chunk))
        }
        processBufferedResponsesLocked()
    }

    private func promotePreSendBuffersLocked() {
        guard !preSendBuffers.isEmpty else { return }
        receiveBuffers.append(contentsOf: preSendBuffers.map {
            BufferedResponse(sequence: $0.sequence, text: $0.text)
        })
        preSendBuffers.removeAll()
    }

    private func processBufferedResponsesLocked() {
        if let command = pending, !command.isSent { return }
        let target = pending
        var index = 0
        var didCompletePending = false

        while index < receiveBuffers.count {
            var current = receiveBuffers[index]
            let frames = ELMFraming.extractFrames(
                from: &current.text,
                sequence: current.sequence,
                activeSequence: activeSequence
            )

            for frame in frames {
                if let target, frame.isActive, frame.sequence == target.sequence,
                   let active = pending, active.id == target.id {
                    if handleFrameLocked(frame.text, command: active.command, id: active.id) {
                        didCompletePending = true
                    }
                } else {
                    recordUnsolicitedFrameLocked(frame.text)
                }
            }

            if current.text.isEmpty {
                receiveBuffers.remove(at: index)
            } else {
                receiveBuffers[index] = current
                index += 1
            }
        }

        sweepOrphanedBufferTailsLocked(includingActive: false)
        if didCompletePending {
            startNextCommandLocked()
        }
    }

    private func handleFrameLocked(_ frame: String, command: String, id: UInt64) -> Bool {
        if rawFrames.count >= maxRawFrames {
            rawFrames.removeFirst(rawFrames.count - maxRawFrames + 1)
        }
        rawFrames.append(
            ELMRawFrame(
                sequence: pending?.sequence ?? activeSequence,
                text: frame,
                receivedAt: Date()
            )
        )

        let classification = ELMFrameClassifier.classify(frame, command: command)
        let classificationName = Self.classificationName(classification)
        recordLog(
            category: .elm327,
            severity: Self.responseSeverity(classification),
            name: "commandResponseReceived",
            message: "Получен кадр ответа ELM327: \(classificationName).",
            sessionIdentifier: "generation-\(generation)",
            operationIdentifier: "send-\(id)",
            commandIdentifier: "cmd-\(id)",
            correlation: pending?.correlation,
            metadata: ["classification": classificationName, "command": command],
            rawResponse: frame,
            errorClass: Self.responseErrorClass(classification)
        )

        switch classification {
        case .completedResponse(let payload), .adapterInfo(let payload):
            resumeCommandLocked(id: id, .success(payload), startNext: false)
            return true
        case .noData:
            resumeCommandLocked(id: id, .failure(ELMError.noData()), startNext: false)
            return true
        case .adapterError(let message):
            resumeCommandLocked(id: id, .failure(ELMError.adapterError(message)), startNext: false)
            return true
        case .negativeResponse(let rawResponse):
            resumeCommandLocked(id: id, .failure(ELMError.negativeResponse(rawResponse)), startNext: false)
            return true
        case .multipleResponses:
            resumeCommandLocked(id: id, .failure(ELMError.multipleResponses), startNext: false)
            return true
        case .unexpected(let message):
            resumeCommandLocked(id: id, .failure(ELMError.unexpectedResponse(message)), startNext: false)
            return true
        case .emptyResponse, .echo:
            resumeCommandLocked(id: id, .failure(ELMError.emptyResponse), startNext: false)
            return true
        case .searching, .busInitOK, .incompleteResponse:
            return false
        }
    }

    private static func classificationName(_ classification: ELMFrameClassification) -> String {
        switch classification {
        case .completedResponse: return "completedResponse"
        case .adapterInfo: return "adapterInfo"
        case .noData: return "noData"
        case .adapterError: return "adapterError"
        case .negativeResponse: return "negativeResponse"
        case .multipleResponses: return "multipleResponses"
        case .unexpected: return "unexpected"
        case .emptyResponse: return "emptyResponse"
        case .echo: return "echo"
        case .searching: return "searching"
        case .busInitOK: return "busInitOK"
        case .incompleteResponse: return "incompleteResponse"
        }
    }

    private static func responseSeverity(_ classification: ELMFrameClassification) -> DiagnosticLogSeverity {
        switch classification {
        case .completedResponse, .adapterInfo, .searching, .busInitOK, .incompleteResponse, .echo:
            return .debug
        case .noData, .emptyResponse:
            return .warning
        case .adapterError, .negativeResponse, .multipleResponses, .unexpected:
            return .error
        }
    }

    private static func responseErrorClass(_ classification: ELMFrameClassification) -> DiagnosticLogErrorClass? {
        switch classification {
        case .adapterError, .negativeResponse, .multipleResponses, .unexpected:
            return .protocolError
        case .noData, .emptyResponse:
            return .protocolError
        default:
            return nil
        }
    }

    private func sweepOrphanedBufferTailsLocked(includingActive: Bool) {
        var index = 0
        while index < receiveBuffers.count {
            let buffer = receiveBuffers[index]
            let isOrphan = buffer.sequence < activeSequence
                || (includingActive && buffer.sequence == activeSequence)
                || pending == nil
            guard isOrphan else {
                index += 1
                continue
            }

            if !buffer.text.isEmpty {
                recordUnsolicitedFrameLocked(buffer.text)
            }
            receiveBuffers.remove(at: index)
        }
    }

    private func recordUnsolicitedFrameLocked(_ response: String) {
        guard !response.isEmpty else { return }
        recordLog(
            category: .elm327,
            severity: .debug,
            name: "unsolicitedFrame",
            message: "Получен неожиданный кадр вне активной команды.",
            sessionIdentifier: "generation-\(generation)",
            rawResponse: response
        )
        unsolicitedFrames.append(response)
        if unsolicitedFrames.count > maxUnsolicitedFrames {
            unsolicitedFrames.removeFirst(unsolicitedFrames.count - maxUnsolicitedFrames)
        }
    }

    private func handleTransportFailureLocked(
        error: ELMError,
        generation currentGeneration: UInt64,
        status statusText: String? = nil
    ) {
        guard generation == currentGeneration else { return }
        recordLog(
            category: .connection,
            severity: .error,
            name: "transportFailureHandled",
            message: DiagnosticLogSanitizer.text("Ошибка транспорта приведена к состоянию отключения: \(error.localizedDescription)."),
            sessionIdentifier: "generation-\(currentGeneration)",
            errorClass: Self.logErrorClass(for: error)
        )
        if let command = pending {
            resumeCommandLocked(id: command.id, .failure(error), startNext: false)
        }
        teardownLocked(
            error: error,
            status: statusText.map(DiagnosticLogSanitizer.text)
                ?? DiagnosticLogSanitizer.errorDescription(error)
        )
    }

    private func resumeCommandLocked(
        id: UInt64,
        _ result: Result<String, Error>,
        startNext: Bool
    ) {
        guard let command = pending, command.id == id else { return }
        pending = nil
        preSendBuffers.removeAll()
        command.timeout?.cancel()
        cancelledCommands.remove(id)
        switch result {
        case .success(let response):
            command.continuation.resume(returning: response)
        case .failure(let error):
            command.continuation.resume(throwing: error)
        }

        if startNext {
            startNextCommandLocked()
        }
    }

    private func teardownLocked(
        error: ELMError,
        status statusText: String,
        correlation: DiagnosticCorrelation? = nil
    ) {
        let previousGeneration = generation
        generation += 1
        let isPlannedClose: Bool
        switch error {
        case .disconnected, .cancelled:
            isPlannedClose = true
        default:
            isPlannedClose = false
        }
        recordLog(
            category: .connection,
            severity: isPlannedClose ? .info : .error,
            name: "connectionClosed",
            message: DiagnosticLogSanitizer.text("Соединение закрыто: \(statusText)"),
            sessionIdentifier: "generation-\(generation)",
            correlation: correlation,
            metadata: [
                "previousGeneration": "\(previousGeneration)",
                "generation": "\(generation)",
                "reason": error.logIdentifier
            ],
            errorClass: Self.logErrorClass(for: error)
        )
        recordLog(
            category: .connection,
            severity: .debug,
            name: "sessionGenerationAdvanced",
            message: "Генерация сессии увеличена при закрытии.",
            sessionIdentifier: "generation-\(generation)",
            correlation: correlation,
            metadata: ["from": "\(previousGeneration)", "to": "\(generation)"]
        )

        connectWorkItem?.cancel()
        connectWorkItem = nil

        if let command = pending {
            pending = nil
            preSendBuffers.removeAll()
            command.timeout?.cancel()
            command.continuation.resume(throwing: error)
        }

        for queued in commandQueue {
            queued.continuation.resume(throwing: error)
        }
        commandQueue.removeAll()

        if let continuation = connectContinuation {
            connectContinuation = nil
            continuation.resume(throwing: error)
        }

        connectAttemptID = nil
        cancelledConnectAttempts.removeAll()
        cancelledCommands.removeAll()
        receiveLoopActive = false
        receiveBuffers.removeAll()
        preSendBuffers.removeAll()
        unsolicitedFrames.removeAll()
        activeSequence = 0
        phase = .idle

        transport.cancel()

        publish(isConnected: false, status: statusText)
    }

    private func mapTransportFailure(_ failure: TransportFailure) -> ELMError {
        switch failure {
        case .invalidAddress:
            return .invalidAddress
        case .notReady:
            return .notConnected
        case .sendFailed(let message), .receiveFailed(let message):
            return .connectionFailed(message)
        case .closed:
            return .connectionFailed("Соединение закрыто адаптером.")
        }
    }

    private func publish(isConnected connected: Bool, status statusText: String) {
        let safeStatus = DiagnosticLogSanitizer.text(statusText)
        recordLog(
            category: .connection,
            severity: .debug,
            name: "connectionStateChanged",
            message: DiagnosticLogSanitizer.text(stateDescription(isConnected: connected, status: safeStatus)),
            correlation: activeConnectionCorrelation,
            metadata: ["connected": connected ? "true" : "false"]
        )
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isConnected = connected
            self.status = safeStatus
        }
    }

    private func stateDescription(isConnected connected: Bool, status statusText: String) -> String {
        "\(connected ? "Подключено" : "Нет соединения"): \(statusText)"
    }
}

extension ELM327Client {
    var connectionStatePublisher: AnyPublisher<(Bool, String), Never> {
        Publishers.CombineLatest($isConnected, $status).eraseToAnyPublisher()
    }
}
