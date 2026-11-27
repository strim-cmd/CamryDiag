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
}

final class DiagnosticsUseCase: DiagnosticsUseCaseProtocol, @unchecked Sendable {
    private let session: DiagnosticSession
    let pidSupportCache = PIDSupportCache()

    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> {
        session.statePublisher
    }

    init(session: DiagnosticSession) {
        self.session = session
    }

    func connect(host: String, port: UInt16) async throws -> AdapterInitializationResult {
        pidSupportCache.reset()
        do {
            try await session.connect(host: host, port: port)
            let report = mapped(try await session.initialize())
            let pidSupport: PIDSupportReport
            if case .initialized = report.state {
                pidSupport = (await discoverSupportedPIDs()).report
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
                log: combinedLog
            )
        } catch {
            throw mapped(error)
        }
    }

    func disconnect() async {
        await session.disconnect()
        pidSupportCache.reset()
    }

    func discoverSupportedPIDs() async -> PIDSupportResult {
        let startedAt = Date()
        var supported = Set<UInt8>()
        var processed: [PIDRangeDiscovery] = []
        var unconfirmed = OBDPIDRange.allCases.map(\.commandString)
        var failure: PIDSupportFailure?
        var shouldStop = false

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

            let rawResponse: String
            do {
                rawResponse = try await session.send(range.commandString)
            } catch {
                failure = mappedPIDFailure(error, rawResponse: nil)
                shouldStop = true
                break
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

        for service in DTCService.allCases {
            states[service.category] = .reading
            _ = await session.takeUnsolicitedFrames(after: service.rawValue)
            do {
                let response = try await session.send(service.rawValue)
                let additionalFrames = await session.takeUnsolicitedFrames(after: service.rawValue)
                let parsed = try DTCParser.parse(responses: [response] + additionalFrames, for: service)
                states[service.category] = parsed.codes.isEmpty ? .empty : .success(parsed.codes)
                lines.append(
                    "\(service.rawValue): \(parsed.rawResponses.joined(separator: " | ")) → \(dtcStateDescription(states[service.category] ?? .notRead))"
                )
            } catch {
                _ = await session.takeUnsolicitedFrames(after: service.rawValue)
                let state = dtcState(from: error)
                states[service.category] = state
                lines.append("\(service.rawValue): ошибка чтения — \(dtcStateDescription(state))")
            }
        }

        return DTCResult(
            states: states,
            readAt: startedAt,
            log: DiagnosticLog(text: lines.joined(separator: "\n"))
        )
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
