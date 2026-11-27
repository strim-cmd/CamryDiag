import Foundation
import Combine

protocol DiagnosticsUseCaseProtocol: Sendable {
    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> { get }
    var pidSupportCache: PIDSupportCache { get }

    func connect(host: String, port: UInt16) async throws -> AdapterInitializationResult
    func disconnect() async
    func discoverSupportedPIDs() async -> PIDSupportResult
    func refreshLiveData() async throws -> LiveDataResult
    func readCodes() async -> DTCResult
    func readFreezeFrame(frame: UInt8) async -> FreezeFrameResult
}

final class DiagnosticsUseCase: DiagnosticsUseCaseProtocol, @unchecked Sendable {
    private let session: DiagnosticSession
    private let generationLock = NSLock()
    private var discoveryGeneration: UInt64 = 0
    let pidSupportCache = PIDSupportCache()

    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> {
        session.statePublisher
    }

    init(session: DiagnosticSession) {
        self.session = session
    }

    func connect(host: String, port: UInt16) async throws -> AdapterInitializationResult {
        let generation = bumpDiscoveryGeneration()
        pidSupportCache.reset()
        do {
            try await session.connect(host: host, port: port)
            let report = mapped(try await session.initialize())
            let pidSupport: PIDSupportReport
            if case .initialized = report.state {
                pidSupport = (await discoverSupportedPIDs(generation: generation)).report
            } else {
                pidSupport = .notDiscovered
            }
            let combinedLog = DiagnosticLog(
                text: [log(from: report).text, log(from: pidSupport).text]
                    .joined(separator: "\n")
            )
            return AdapterInitializationResult(
                report: report,
                pidSupport: pidSupport,
                log: combinedLog,
                initializationLog: DiagnosticLog(text: log(from: report).text),
                pidSupportLog: DiagnosticLog(text: log(from: pidSupport).text)
            )
        } catch {
            throw mapped(error)
        }
    }

    func disconnect() async {
        _ = bumpDiscoveryGeneration()
        await session.disconnect()
        pidSupportCache.reset()
    }

    func discoverSupportedPIDs() async -> PIDSupportResult {
        let generation = bumpDiscoveryGeneration()
        return await discoverSupportedPIDs(generation: generation)
    }

    private func discoverSupportedPIDs(generation: UInt64) async -> PIDSupportResult {
        let startedAt = Date()
        var supported = Set<UInt8>()
        var processed: [PIDRangeDiscovery] = []
        var unconfirmed = OBDPIDRange.allCases.map(\.commandString)
        var failure: PIDSupportFailure?
        var shouldStop = false

        guard isCurrentDiscoveryGeneration(generation) else {
            return stalePIDSupportResult()
        }

        pidSupportCache.update(
            PIDSupportReport(
                state: .discovering,
                supportedPIDs: [],
                processedRanges: [],
                unconfirmedRanges: unconfirmed,
                failure: nil,
                discoveredAt: startedAt
            )
        )

        for range in OBDPIDRange.allCases {
            guard !shouldStop else { break }
            guard isCurrentDiscoveryGeneration(generation) else {
                return stalePIDSupportResult()
            }

            let rawResponse: String
            do {
                rawResponse = try await session.send(range.commandString)
            } catch {
                guard isCurrentDiscoveryGeneration(generation) else {
                    return stalePIDSupportResult()
                }
                failure = mappedPIDFailure(error, rawResponse: nil)
                shouldStop = true
                break
            }

            guard isCurrentDiscoveryGeneration(generation) else {
                return stalePIDSupportResult()
            }

            let bitmap: OBDPIDBitmap
            do {
                bitmap = try OBDParser.supportedPIDBitmap(rawResponse, for: range)
            } catch {
                failure = mappedPIDFailure(error, rawResponse: rawResponse)
                shouldStop = true
                break
            }

            supported.formUnion(bitmap.supportedPIDs)
            processed.append(
                PIDRangeDiscovery(
                    command: range.commandString,
                    firstPID: range.firstPID,
                    lastPID: range.lastPID,
                    status: .completed(hasNextRange: bitmap.hasNextRange),
                    rawResponse: rawResponse
                )
            )
            if !unconfirmed.isEmpty {
                unconfirmed.removeFirst()
            }
            if !bitmap.hasNextRange {
                shouldStop = true
            }
        }

        guard isCurrentDiscoveryGeneration(generation) else {
            return stalePIDSupportResult()
        }

        let state: PIDSupportState
        if processed.isEmpty {
            state = .failed(failure ?? .unknown("Supported PID discovery did not run."))
        } else if let failure {
            state = .partiallyDiscovered(failure)
        } else {
            state = .completed
        }

        let report = PIDSupportReport(
            state: state,
            supportedPIDs: supported.sorted(),
            processedRanges: processed,
            unconfirmedRanges: unconfirmed,
            failure: failure,
            discoveredAt: startedAt
        )
        pidSupportCache.update(report)
        return PIDSupportResult(report: report, log: log(from: report))
    }

    private func stalePIDSupportResult() -> PIDSupportResult {
        PIDSupportResult(
            report: .notDiscovered,
            log: DiagnosticLog(text: "Обнаружение PID отменено: сессия изменена.")
        )
    }

    private func bumpDiscoveryGeneration() -> UInt64 {
        generationLock.lock()
        defer { generationLock.unlock() }
        discoveryGeneration += 1
        return discoveryGeneration
    }

    private func isCurrentDiscoveryGeneration(_ generation: UInt64) -> Bool {
        generationLock.lock()
        defer { generationLock.unlock() }
        return generation == discoveryGeneration
    }

    func refreshLiveData() async throws -> LiveDataResult {
        var readings: [OBDParameterID: PIDParameterReading] = [:]
        var lines = ["Данные обновлены."]

        for metadata in OBDMetadataCatalog.implemented {
            let support = pidSupportCache.supportStatus(for: metadata.standard.pid)
            let command = metadata.technical.command
            let reading: PIDParameterReading

            switch support {
            case .unsupported:
                let reason = "PID \(hex(metadata.standard.pid)) подтверждён как неподдерживаемый; запрос пропущен."
                reading = PIDParameterReading(
                    id: metadata.id,
                    metadata: metadata,
                    support: support,
                    read: .unavailable(reason)
                )
                lines.append("\(command): \(reason)")
            case .supported, .unknown, .notDiscovered, .discoveryIncomplete:
                do {
                    let response = try await session.send(command)
                    let decoded = try OBDLiveDataDecoder.decode(metadata: metadata, from: response)
                    reading = PIDParameterReading(
                        id: metadata.id,
                        metadata: metadata,
                        support: support,
                        read: .value(decoded)
                    )
                    lines.append("\(command): \(response) → \(String(format: "%g", decoded.value)) \(decoded.unit ?? "")")
                } catch {
                    let reason = pidReadFailureDescription(error)
                    reading = PIDParameterReading(
                        id: metadata.id,
                        metadata: metadata,
                        support: support,
                        read: .readError(reason)
                    )
                    lines.append("\(command): ошибка чтения — \(reason)")
                }
            }

            readings[metadata.id] = reading
        }

        let snapshot = LiveDataSnapshot(
            rpm: intValue(.engineRPM, in: readings),
            coolant: intValue(.coolantTemperature, in: readings),
            speed: intValue(.vehicleSpeed, in: readings),
            parameters: readings
        )
        return LiveDataResult(snapshot: snapshot, log: DiagnosticLog(text: lines.joined(separator: "\n")))
    }

    func readCodes() async -> DTCResult {
        let startedAt = Date()
        var states: [DTCCategory: DTCReadState] = Dictionary(
            uniqueKeysWithValues: DTCCategory.allCases.map { ($0, DTCReadState.notRead) }
        )
        var lines = ["Чтение DTC."]
        var categoryLogs: [DTCCategory: DiagnosticLog] = [:]
        var readAtByCategory: [DTCCategory: Date] = [:]

        for service in DTCService.allCases {
            states[service.category] = .reading
            _ = await session.takeUnsolicitedFrames(after: service.rawValue)
            let line: String
            do {
                let response = try await session.send(service.rawValue)
                let additionalFrames = await session.takeUnsolicitedFrames(after: service.rawValue)
                let parsed = try DTCParser.parse(responses: [response] + additionalFrames, for: service)
                states[service.category] = parsed.codes.isEmpty ? .empty : .success(parsed.codes)
                line = "\(service.rawValue): \(parsed.rawResponses.joined(separator: " | ")) → \(dtcStateDescription(states[service.category] ?? .notRead))"
                readAtByCategory[service.category] = Date()
            } catch {
                _ = await session.takeUnsolicitedFrames(after: service.rawValue)
                let state = dtcState(from: error)
                states[service.category] = state
                line = "\(service.rawValue): ошибка чтения — \(dtcStateDescription(state))"
            }
            categoryLogs[service.category] = DiagnosticLog(text: line)
            lines.append(line)
        }

        return DTCResult(
            states: states,
            readAt: startedAt,
            log: DiagnosticLog(text: lines.joined(separator: "\n")),
            logs: categoryLogs,
            readAtByCategory: readAtByCategory
        )
    }

    func readFreezeFrame(frame: UInt8) async -> FreezeFrameResult {
        let startedAt = Date()
        var lines = ["Чтение freeze frame, кадр \(frame)."]

        do {
            let supportCommand = FreezeFrameCommand.make(pid: .supportedPIDs, frame: frame)
            let supportResponse = try await sendFreezeFrame(
                supportCommand,
                pid: FreezeFramePID.supportedPIDs.rawValue,
                frame: frame
            )
            let supportedPIDs = try FreezeFrameParser.supportedPIDs(from: supportResponse)
            lines.append("\(supportCommand): \(supportResponse.rawResponse) → PID Mode 02: \(supportedPIDs.sorted().map { hex($0) }.joined(separator: ", "))")

            let dtcCommand = FreezeFrameCommand.make(pid: .triggeringDTC, frame: frame)
            let dtcResponse = try await sendFreezeFrame(
                dtcCommand,
                pid: FreezeFramePID.triggeringDTC.rawValue,
                frame: frame
            )
            let dtc: DiagnosticCode?
            do {
                dtc = try FreezeFrameParser.triggeringDTC(from: dtcResponse)
            } catch {
                let state = freezeFrameState(from: error)
                lines.append("\(dtcCommand): ошибка разбора DTC — \(freezeFrameStateDescription(state))")
                return FreezeFrameResult(
                    state: state,
                    log: DiagnosticLog(text: lines.joined(separator: "\n")),
                    readAt: startedAt
                )
            }
            guard let dtc = dtc else {
                let state = FreezeFrameReadState.noFrame(frame)
                lines.append("\(dtcCommand): \(dtcResponse.rawResponse) → кадр не содержит DTC")
                return FreezeFrameResult(
                    state: state,
                    log: DiagnosticLog(text: lines.joined(separator: "\n")),
                    readAt: startedAt
                )
            }
            lines.append("\(dtcCommand): \(dtcResponse.rawResponse) → \(dtc.code)")

            var parameters: [OBDParameterID: FreezeFrameParameter] = [:]
            for id in OBDParameterID.allCases {
                guard let pid = FreezeFrameDecoder.pid(for: id),
                      let mode02PID = FreezeFramePID(rawValue: pid),
                      let metadata = OBDMetadataCatalog.metadata(for: id) else {
                    continue
                }
                let supportStatus: FreezeFrameSupportStatus = supportedPIDs.contains(pid)
                    ? .supported
                    : .unsupported
                if supportStatus == .unsupported {
                    parameters[id] = FreezeFrameParameter(
                        id: id,
                        pid: pid,
                        metadata: metadata,
                        support: .unsupported,
                        read: .notRead
                    )
                    lines.append("\(hex(pid)): не подтверждён в Mode 02 bitmap")
                    continue
                }

                let command = FreezeFrameCommand.make(pid: mode02PID, frame: frame)
                do {
                    let response = try await sendFreezeFrame(
                        command,
                        pid: pid,
                        frame: frame
                    )
                    let value = try FreezeFrameDecoder.decode(response)
                    parameters[id] = FreezeFrameParameter(
                        id: id,
                        pid: pid,
                        metadata: metadata,
                        support: .supported,
                        read: .success(value)
                    )
                    lines.append("\(command): \(response.rawResponse) → \(String(format: "%g", value.value)) \(value.unit ?? "")")
                } catch {
                    let readState = freezeFrameParameterState(from: error)
                    parameters[id] = FreezeFrameParameter(
                        id: id,
                        pid: pid,
                        metadata: metadata,
                        support: .supported,
                        read: readState
                    )
                    lines.append("\(command): ошибка чтения — \(error.localizedDescription)")
                }
            }

            let snapshot = FreezeFrameSnapshot(
                frame: frame,
                dtc: dtc,
                source: dtcResponse.source,
                parameters: parameters,
                supportedPIDs: supportedPIDs,
                rawSupportResponse: supportResponse.rawResponse,
                receivedAt: Date()
            )
            return FreezeFrameResult(
                state: .success(snapshot),
                log: DiagnosticLog(text: lines.joined(separator: "\n")),
                readAt: startedAt
            )
        } catch {
            let state = freezeFrameState(from: error)
            lines.append("ошибка чтения — \(freezeFrameStateDescription(state))")
            return FreezeFrameResult(
                state: state,
                log: DiagnosticLog(text: lines.joined(separator: "\n")),
                readAt: startedAt
            )
        }
    }

    private func sendFreezeFrame(
        _ command: String,
        pid: UInt8,
        frame: UInt8
    ) async throws -> FreezeFrameParsedResponse {
        _ = await session.takeUnsolicitedFrames(after: command)
        do {
            let response = try await session.send(command)
            let additionalFrames = await session.takeUnsolicitedFrames(after: command)
            return try FreezeFrameParser.parse(
                responses: [response] + additionalFrames,
                expectingPID: pid,
                frame: frame
            )
        } catch {
            _ = await session.takeUnsolicitedFrames(after: command)
            throw error
        }
    }

    private func freezeFrameState(from error: Error) -> FreezeFrameReadState {
        if let decodeError = error as? FreezeFrameDecoderError {
            return .failed(.invalidResponse(decodeError.localizedDescription))
        }
        if let decodeError = error as? OBDLiveDataDecoderError {
            return .failed(.invalidResponse(decodeError.localizedDescription))
        }
        if let parseError = error as? FreezeFrameParseError {
            switch parseError {
            case .noData:
                return .unavailable("NO DATA")
            case .adapterError(let message):
                return .failed(.adapter(message))
            case .negativeResponse(let nrc):
                if let nrc, [0x11, 0x22, 0x31].contains(nrc) {
                    return .unavailable(parseError.localizedDescription)
                }
                return .failed(.invalidResponse(parseError.localizedDescription))
            case .multipleResponses:
                return .failed(.invalidResponse("несколько ответов ECU; ответы не объединены"))
            case .malformed, .wrongService, .wrongPID, .wrongFrame, .invalidPayloadLength:
                return .failed(.invalidResponse(parseError.localizedDescription))
            }
        }

        switch dtcState(from: error) {
        case .unavailable(let reason):
            return .unavailable(reason)
        case .failed(let failure):
            return .failed(failure)
        case .notRead, .reading, .empty, .success:
            return .failed(.invalidResponse("непредвиденное состояние чтения"))
        }
    }

    private func freezeFrameStateDescription(_ state: FreezeFrameReadState) -> String {
        switch state {
        case .notRead: return "не читалось"
        case .reading: return "читается"
        case .noFrame(let frame): return "кадр \(frame) отсутствует"
        case .success(let snapshot):
            let dtc = snapshot.dtc?.code ?? "—"
            return "DTC \(dtc), параметров \(snapshot.parameters.count)"
        case .unavailable(let reason): return "нет данных: \(reason)"
        case .failed(let failure): return "ошибка: \(failure.localizedDescription)"
        }
    }

    private func freezeFrameParameterState(from error: Error) -> FreezeFrameParameterReadState {
        switch freezeFrameState(from: error) {
        case .unavailable(let reason):
            return .unavailable(reason)
        case .failed(let failure):
            return .failed(failure.localizedDescription)
        case .notRead, .reading, .noFrame, .success:
            return .failed(error.localizedDescription)
        }
    }

    private func dtcState(from error: Error) -> DTCReadState {
        if let failure = error as? DiagnosticFailure { return .failed(failure) }

        if let failure = error as? DTCParseError {
            switch failure {
            case .noData:
                return .unavailable("NO DATA")
            case .adapterError(let message):
                return .failed(.adapter(message))
            case .negativeResponse(let nrc):
                let suffix = nrc.map { String(format: " NRC %02X", $0) } ?? ""
                return .failed(.invalidResponse("отрицательный ответ\(suffix)"))
            case .multipleResponses:
                return .failed(.invalidResponse("несколько ответов ECU; ответы не объединены"))
            case .invalidHex, .incompleteResponse, .wrongService, .dtcCountMismatch,
                 .oddPayloadLength, .truncatedDTC:
                return .failed(.invalidResponse(failure.localizedDescription))
            }
        }

        if let failure = error as? ELMError {
            switch failure {
            case .invalidAddress:
                return .failed(.invalidEndpoint)
            case .notConnected, .disconnected:
                return .failed(.notConnected)
            case .commandInProgress, .queueFull, .connectInProgress:
                return .failed(.busy)
            case .cancelled:
                return .failed(.cancelled)
            case .timeout(let message), .connectionFailed(let message):
                return .failed(.transport(message))
            case .bufferOverflow:
                return .failed(.transport(failure.localizedDescription))
            case .adapterError(let message):
                return .failed(.adapter(message))
            case .noData:
                return .unavailable("NO DATA")
            case .emptyResponse, .negativeResponse, .multipleResponses, .unexpectedResponse, .invalidCommand:
                return .failed(.invalidResponse(failure.localizedDescription))
            }
        }

        return .failed(.transport(error.localizedDescription))
    }

    private func dtcStateDescription(_ state: DTCReadState) -> String {
        switch state {
        case .notRead: return "не читалось"
        case .reading: return "читается"
        case .success(let codes):
            let values = codes.map(\.code).joined(separator: ", ")
            return values.isEmpty ? "коды не возвращены" : values
        case .empty: return "кодов нет"
        case .unavailable(let reason): return "нет данных: \(reason)"
        case .failed(let failure): return "ошибка: \(failure.localizedDescription)"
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
            ecuRawResponse: ecuRawResponse(from: report.ecuCommunication, fallback: report.rawObdResponse),
            failure: failure,
            commands: report.steps.enumerated().map { index, step in
                AdapterInitializationCommandResult(
                    sequence: index + 1,
                    command: step.command,
                    rawResponses: step.rawResponses,
                    outcome: mapped(step.result)
                )
            },
            transcript: report.transcript.map {
                AdapterTranscriptEntry(command: $0.command, rawResponses: $0.rawResponses)
            },
            startedAt: report.startedAt,
            finishedAt: report.finishedAt
        )
    }

    private func mapped(_ result: ELMInitializationStepResult) -> AdapterInitializationCommandOutcome {
        switch result {
        case .succeeded: return .succeeded
        case .failed(let failure): return .failed(mapped(failure))
        }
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

    private func ecuRawResponse(
        from communication: ELMECUCommunicationResult,
        fallback: String?
    ) -> String? {
        switch communication {
        case .notChecked:
            return fallback
        case .responded(let rawResponse):
            return rawResponse
        case .noData(let rawResponse), .negativeResponse(let rawResponse), .malformed(let rawResponse):
            return rawResponse ?? fallback
        case .failed(_, let rawResponse):
            return rawResponse ?? fallback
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

    private func hex(_ value: UInt8) -> String {
        String(format: "%02X", value)
    }

    private func intValue(
        _ id: OBDParameterID,
        in readings: [OBDParameterID: PIDParameterReading]
    ) -> Int? {
        guard let value = readings[id]?.numericValue else { return nil }
        return Int(value)
    }

    private func pidReadFailureDescription(_ error: Error) -> String {
        if let failure = error as? OBDLiveDataDecoderError {
            return failure.localizedDescription
        }
        return error.localizedDescription
    }

    private func log(from report: AdapterInitializationReport) -> DiagnosticLog {
        let lines = report.transcript.map { entry in
            "\(entry.command): \(entry.rawResponses.joined(separator: " | "))"
        }
        return DiagnosticLog(text: lines.joined(separator: "\n"))
    }

    private func log(from report: PIDSupportReport) -> DiagnosticLog {
        let supported = report.supportedPIDs
            .map { String(format: "%02X", $0) }
            .joined(separator: ", ")
        let ranges = report.processedRanges.map { range in
            "\(range.command): \(range.rawResponse ?? "—")"
        }
        let unconfirmed = report.unconfirmedRanges.joined(separator: ", ")
        let lines = [
            "Поиск PID: \(pidStateDescription(report.state))",
            "Поддерживаемые PID: \(supported.isEmpty ? "—" : supported)",
            "Неподтверждённые диапазоны: \(unconfirmed.isEmpty ? "—" : unconfirmed)"
        ] + ranges + (report.failure.map { ["Ошибка поиска PID: \($0.description)"] } ?? [])
        return DiagnosticLog(text: lines.joined(separator: "\n"))
    }

    private func pidStateDescription(_ state: PIDSupportState) -> String {
        switch state {
        case .notDiscovered: return "не выполнялся"
        case .discovering: return "выполняется"
        case .completed: return "завершён"
        case .partiallyDiscovered(let failure): return "частично: \(failure.description)"
        case .failed(let failure): return "ошибка: \(failure.description)"
        }
    }

    private func mappedPIDFailure(_ error: Error, rawResponse: String?) -> PIDSupportFailure {
        if let failure = error as? OBDPIDBitmapError {
            switch failure {
            case .noData: return .noData(rawResponse)
            case .negativeResponse: return .negativeResponse(rawResponse)
            case .emptyResponse: return .malformedResponse("пустой ответ адаптера")
            case .multipleResponses: return .malformedResponse("несколько ответов ECU")
            case .malformedResponse(let message): return .malformedResponse(message)
            case .invalidLength(let count): return .malformedResponse("Некорректная длина bitmap: \(count) байт.")
            case .wrongMode(let actual): return .wrongMode(actual: actual)
            case .wrongPID(let expected, let actual):
                return .wrongPID(expected: expected, actual: actual)
            case .reservedContinuationSet: return .reservedContinuationSet
            }
        }

        if let failure = error as? ELMError {
            switch failure {
            case .noData: return .noData(rawResponse)
            case .negativeResponse: return .negativeResponse(rawResponse)
            case .timeout(let message): return .timeout(message)
            case .cancelled: return .cancellation
            case .connectionFailed(let message): return .connection(message)
            case .adapterError(let message): return .adapter(message)
            case .multipleResponses: return .malformedResponse("несколько ответов ECU")
            case .unexpectedResponse(let message): return .malformedResponse(message)
            case .emptyResponse: return .malformedResponse("пустой ответ адаптера")
            case .notConnected, .disconnected, .invalidAddress, .bufferOverflow:
                return .connection(failure.localizedDescription)
            case .invalidCommand, .commandInProgress, .queueFull, .connectInProgress:
                return .adapter(failure.localizedDescription)
            }
        }

        if let failure = error as? OBDParseError {
            switch failure {
            case .noData: return .noData(rawResponse)
            case .negativeResponse: return .negativeResponse(rawResponse)
            case .multipleResponses: return .malformedResponse("несколько ответов ECU")
            case .adapterError(let message): return .adapter(message)
            case .invalidHex, .incompleteResponse, .dtcCountMismatch:
                return .malformedResponse(failure.localizedDescription)
            }
        }

        return .unknown(error.localizedDescription)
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
