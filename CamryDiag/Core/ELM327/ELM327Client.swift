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
    case noData
    case adapterError(String)
    case negativeResponse
    case unexpectedResponse(String)
    case multipleResponses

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
        case .noData: return "Адаптер не получил ответа от ECU."
        case .adapterError(let message): return "Ошибка адаптера: \(message)"
        case .negativeResponse: return "ECU вернул отрицательный ответ."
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
        let continuation: CheckedContinuation<String, Error>
        var timeout: DispatchWorkItem?
        var isSent = false

        init(
            id: UInt64,
            sequence: UInt64,
            command: String,
            continuation: CheckedContinuation<String, Error>
        ) {
            self.id = id
            self.sequence = sequence
            self.command = command
            self.continuation = continuation
        }
    }

    private struct QueuedCommand {
        let id: UInt64
        let expectedGeneration: UInt64
        let payload: Data
        let command: String
        let continuation: CheckedContinuation<String, Error>
    }

    private let queue = DispatchQueue(label: "CamryDiag.ELM327")
    private let transport: ELMTransport
    private let connectTimeout: TimeInterval
    private let commandTimeout: TimeInterval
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
        commandTimeout: TimeInterval = 10
    ) {
        self.transport = transport
        self.connectTimeout = connectTimeout
        self.commandTimeout = commandTimeout
    }

    func connect(host: String, port: UInt16) async throws {
        guard ELMEndpointValidator.isAllowed(host: host) else {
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

    func disconnect() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async { [weak self] in
                guard let self else {
                    continuation.resume()
                    return
                }
                self.teardownLocked(error: .disconnected, status: "Не подключено")
                continuation.resume()
            }
        }
    }

    func send(_ command: String) async throws -> String {
        guard !command.isEmpty,
              allowedCommands.contains(command) || FreezeFrameCommand.isAllowed(command),
              command.unicodeScalars.allSatisfy({ $0.value < 0x80 && $0.value != 0x0D && $0.value != 0x0A }),
              let payload = (command + "\r").data(using: .ascii) else {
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

    func initialize() async -> ELMInitializationReport {
        _ = takeRawFrames()
        let startedAt = Date()
        var steps: [ELMInitializationStep] = []
        var transcript: [ELMTranscriptEntry] = []
        var adapterIdentification: String?
        var protocolBefore: String?
        var protocolAfter: String?
        var rawObdResponse: String?
        var ecuCommunication: ELMECUCommunicationResult = .notChecked

        let atCommands = ["ATZ", "ATE0", "ATL0", "ATS0", "ATH0", "ATSP0", "ATI", "ATDP"]
        for command in atCommands {
            let execution = await runInitializationCommand(command)
            append(execution, command: command, to: &steps, and: &transcript)

            switch execution.result {
            case .success(let response):
                let value = Self.cleanedResponse(response)
                if command == "ATI" {
                    adapterIdentification = value.isEmpty ? nil : value
                }
                if command == "ATDP" {
                    protocolBefore = value.isEmpty ? nil : value
                }
            case .failure(let failure):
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

        let obdExecution = await runInitializationCommand(OBDCommand.supportedPIDs.rawValue)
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

        let protocolExecution = await runInitializationCommand("ATDP")
        append(protocolExecution, command: "ATDP", to: &steps, and: &transcript)
        switch protocolExecution.result {
        case .success(let response):
            let value = Self.cleanedResponse(response)
            protocolAfter = value.isEmpty ? nil : value
        case .failure(let failure):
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
        _ command: String
    ) async -> (rawResponses: [String], result: Result<String, ELMInitializationFailure>) {
        _ = takeRawFrames()
        do {
            let response = try await send(command)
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
        case .negativeResponse:
            return .negativeResponse("7F")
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
        continuation: CheckedContinuation<Void, Error>
    ) {
        if cancelledConnectAttempts.remove(attemptID) != nil {
            continuation.resume(throwing: ELMError.cancelled)
            return
        }

        if phase == .connecting {
            continuation.resume(throwing: ELMError.connectInProgress)
            return
        }

        guard generation == expectedGeneration else {
            continuation.resume(throwing: ELMError.disconnected)
            return
        }

        if phase == .ready {
            teardownLocked(error: .disconnected, status: "Не подключено")
        }

        generation += 1
        let currentGeneration = generation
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
            publish(isConnected: true, status: "Соединение установлено")
            resumeConnectLocked(attemptID, .success(()))
            startReceiveLocked(generation: currentGeneration)
        case .waiting(let message):
            guard phase == .connecting else { return }
            publish(isConnected: false, status: "Ожидание сети: \(message)")
        case .failed(let failure):
            let error = mapTransportFailure(failure)
            if phase == .connecting {
                failConnectLocked(error: error)
            } else {
                handleTransportFailureLocked(error: error, generation: currentGeneration)
            }
        case .cancelled:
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
        resumeConnectLocked(attemptID, .failure(error))
        teardownLocked(error: error, status: error.localizedDescription)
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
        continuation: CheckedContinuation<String, Error>
    ) {
        if cancelledCommands.remove(id) != nil {
            continuation.resume(throwing: ELMError.cancelled)
            return
        }

        guard generation == expectedGeneration else {
            continuation.resume(throwing: ELMError.disconnected)
            return
        }

        guard phase == .ready else {
            continuation.resume(throwing: ELMError.notConnected)
            return
        }

        guard Self.canEnqueue(queuedCount: commandQueue.count) else {
            continuation.resume(throwing: ELMError.queueFull)
            return
        }

        let queued = QueuedCommand(
            id: id,
            expectedGeneration: expectedGeneration,
            payload: payload,
            command: command,
            continuation: continuation
        )

        if pending != nil {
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
        if cancelledCommands.remove(queued.id) != nil {
            queued.continuation.resume(throwing: ELMError.cancelled)
            startNextCommandLocked()
            return
        }

        guard generation == queued.expectedGeneration else {
            queued.continuation.resume(throwing: ELMError.disconnected)
            startNextCommandLocked()
            return
        }

        guard phase == .ready else {
            queued.continuation.resume(throwing: ELMError.notConnected)
            startNextCommandLocked()
            return
        }

        preSendBuffers.removeAll()
        pending = PendingCommand(
            id: queued.id,
            sequence: activeSequence + 1,
            command: queued.command,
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
                self.resumeCommandLocked(id: queued.id, .failure(error), startNext: false)
                self.teardownLocked(error: error, status: error.localizedDescription)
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
                self.resumeCommandLocked(id: queued.id, .failure(error), startNext: false)
                self.teardownLocked(error: error, status: error.localizedDescription)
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
                guard let chunk = String(data: data, encoding: .ascii) else {
                    let failure = ELMError.connectionFailed("Не удалось декодировать ответ адаптера.")
                    self.handleTransportFailureLocked(
                        error: failure,
                        generation: currentGeneration,
                        status: failure.localizedDescription
                    )
                    return
                }
                self.appendLocked(chunk, generation: currentGeneration)
            case .closed(let finalData):
                if let finalData {
                    guard let chunk = String(data: finalData, encoding: .ascii) else {
                        let failure = ELMError.connectionFailed("Не удалось декодировать ответ адаптера.")
                        self.handleTransportFailureLocked(
                            error: failure,
                            generation: currentGeneration,
                            status: failure.localizedDescription
                        )
                        return
                    }
                    self.appendLocked(chunk, generation: currentGeneration)
                }
                let failure = ELMError.connectionFailed("Соединение закрыто адаптером.")
                self.handleTransportFailureLocked(
                    error: failure,
                    generation: currentGeneration,
                    status: failure.localizedDescription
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

        switch ELMFrameClassifier.classify(frame, command: command) {
        case .completedResponse(let payload), .adapterInfo(let payload):
            resumeCommandLocked(id: id, .success(payload), startNext: false)
            return true
        case .noData:
            resumeCommandLocked(id: id, .failure(ELMError.noData), startNext: false)
            return true
        case .adapterError(let message):
            resumeCommandLocked(id: id, .failure(ELMError.adapterError(message)), startNext: false)
            return true
        case .negativeResponse:
            resumeCommandLocked(id: id, .failure(ELMError.negativeResponse), startNext: false)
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
        case .searching, .busInitOK:
            return false
        case .incompleteResponse:
            return false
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
        if let command = pending {
            resumeCommandLocked(id: command.id, .failure(error), startNext: false)
        }
        teardownLocked(error: error, status: statusText ?? error.localizedDescription)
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

    private func teardownLocked(error: ELMError, status statusText: String) {
        generation += 1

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
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isConnected = connected
            self.status = statusText
        }
    }
}

extension ELM327Client {
    var connectionStatePublisher: AnyPublisher<(Bool, String), Never> {
        Publishers.CombineLatest($isConnected, $status).eraseToAnyPublisher()
    }
}
