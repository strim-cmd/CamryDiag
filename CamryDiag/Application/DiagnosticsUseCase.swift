import Foundation
import Combine

protocol DiagnosticsUseCaseProtocol: Sendable {
    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> { get }
    var pidSupportCache: PIDSupportCache { get }

    func connect(host: String, port: UInt16, correlation: DiagnosticCorrelation?) async throws -> AdapterInitializationResult
    func disconnect(correlation: DiagnosticCorrelation?) async
    func discoverSupportedPIDs(correlation: DiagnosticCorrelation?) async -> PIDSupportResult
    func refreshLiveData(correlation: DiagnosticCorrelation?) async throws -> LiveDataResult
    func readCodes(correlation: DiagnosticCorrelation?) async -> DTCResult
    func readFreezeFrame(frame: UInt8, correlation: DiagnosticCorrelation?) async -> FreezeFrameResult
}

extension DiagnosticsUseCaseProtocol {
    func connect(host: String, port: UInt16) async throws -> AdapterInitializationResult {
        try await connect(host: host, port: port, correlation: nil)
    }

    func disconnect() async {
        await disconnect(correlation: nil)
    }

    func discoverSupportedPIDs() async -> PIDSupportResult {
        await discoverSupportedPIDs(correlation: nil)
    }

    func refreshLiveData() async throws -> LiveDataResult {
        try await refreshLiveData(correlation: nil)
    }

    func readCodes() async -> DTCResult {
        await readCodes(correlation: nil)
    }

    func readFreezeFrame(frame: UInt8) async -> FreezeFrameResult {
        await readFreezeFrame(frame: frame, correlation: nil)
    }
}

final class DiagnosticsUseCase: DiagnosticsUseCaseProtocol, @unchecked Sendable {
    private let session: DiagnosticSession
    private let logger: DiagnosticEventLogging
    private let generationLock = NSLock()
    private var discoveryGeneration: UInt64 = 0
    let pidSupportCache = PIDSupportCache()

    var statePublisher: AnyPublisher<DiagnosticConnectionState, Never> {
        session.statePublisher
    }

    init(session: DiagnosticSession, logger: DiagnosticEventLogging = NoOpDiagnosticEventLogger()) {
        self.session = session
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
        logger.record(
            DiagnosticLogEvent(
                category: category,
                severity: severity,
                name: name,
                sessionIdentifier: correlation?.sessionIdentifier ?? sessionIdentifier,
                operationIdentifier: correlation?.operationIdentifier ?? operationIdentifier,
                commandIdentifier: correlation?.commandIdentifier ?? commandIdentifier,
                message: message,
                metadata: metadata,
                rawRequest: rawRequest,
                rawResponse: rawResponse,
                errorClass: errorClass
            )
        )
    }

    private func logErrorClass(for error: Error) -> DiagnosticLogErrorClass {
        if let elm = error as? ELMError {
            switch elm {
            case .timeout: return .timeout
            case .cancelled: return .cancellation
            case .adapterError: return .adapter
            case .noData, .negativeResponse, .emptyResponse, .unexpectedResponse, .multipleResponses, .invalidCommand:
                return .protocolError
            default: return .transport
            }
        }
        if error is OBDParseError || error is OBDPIDBitmapError || error is OBDLiveDataDecoderError
            || error is DTCParseError || error is FreezeFrameParseError || error is FreezeFrameDecoderError {
            return .parser
        }
        return .unknown
    }

    func connect(host: String, port: UInt16, correlation: DiagnosticCorrelation? = nil) async throws -> AdapterInitializationResult {
        let generation = bumpDiscoveryGeneration()
        let operationID = correlation?.operationIdentifier ?? "connect-\(UUID().uuidString)"
        let sessionID = correlation?.sessionIdentifier ?? "discovery-\(generation)"
        let effectiveCorrelation = correlation ?? DiagnosticCorrelation(
            sessionIdentifier: sessionID,
            operationIdentifier: operationID
        )
        pidSupportCache.reset()
        recordLog(
            category: .application,
            severity: .info,
            name: "diagnosticConnectStarted",
            message: "Начато подключение диагностической сессии.",
            sessionIdentifier: sessionID,
            operationIdentifier: operationID
        )
        do {
            try await session.connect(host: host, port: port, correlation: effectiveCorrelation)
            let report = mapped(try await session.initialize(correlation: effectiveCorrelation))
            let pidSupport: PIDSupportReport
            if case .initialized = report.state {
                pidSupport = (await discoverSupportedPIDs(
                    generation: generation,
                    correlation: effectiveCorrelation
                )).report
            } else {
                pidSupport = .notDiscovered
            }
            let combinedLog = DiagnosticLog(
                text: [log(from: report).text, log(from: pidSupport).text]
                    .joined(separator: "\n")
            )
            recordLog(
                category: .application,
                severity: .info,
                name: "diagnosticConnectCompleted",
                message: "Диагностическая сессия подключена и инициализирована.",
            sessionIdentifier: sessionID,
            operationIdentifier: operationID, correlation: effectiveCorrelation,
            metadata: [
                "initialization": report.state.logIdentifier,

                    "pidSupport": pidSupport.state.logIdentifier
                ]
            )
            return AdapterInitializationResult(
                report: report,
                pidSupport: pidSupport,
                log: combinedLog,
                initializationLog: DiagnosticLog(text: log(from: report).text),
                pidSupportLog: DiagnosticLog(text: log(from: pidSupport).text)
            )
        } catch {
            recordLog(
                category: .application,
                severity: .error,
                name: "diagnosticConnectFailed",
                message: DiagnosticLogSanitizer.text("Диагностическая сессия не подключена: \(DiagnosticLogSanitizer.errorDescription(error))"),
                sessionIdentifier: sessionID,
                operationIdentifier: operationID, correlation: effectiveCorrelation,
                errorClass: logErrorClass(for: error)
            )
            throw mapped(error)
        }
    }

    func disconnect(correlation: DiagnosticCorrelation? = nil) async {
        let generation = bumpDiscoveryGeneration()
        let operationID = correlation?.operationIdentifier ?? "disconnect-\(UUID().uuidString)"
        let sessionID = correlation?.sessionIdentifier ?? "discovery-\(generation)"
        let effectiveCorrelation = correlation ?? DiagnosticCorrelation(
            sessionIdentifier: sessionID,
            operationIdentifier: operationID
        )
        recordLog(
            category: .application,
            severity: .info,
            name: "diagnosticDisconnectStarted",
            message: "Начато закрытие диагностической сессии.",
            sessionIdentifier: sessionID,
            operationIdentifier: operationID
        )
        await session.disconnect(correlation: effectiveCorrelation)
        pidSupportCache.reset()
        recordLog(
            category: .application,
            severity: .info,
            name: "diagnosticDisconnectCompleted",
            message: "Диагностическая сессия закрыта.",
            sessionIdentifier: sessionID,
            operationIdentifier: operationID
        )
    }

    func discoverSupportedPIDs(correlation: DiagnosticCorrelation? = nil) async -> PIDSupportResult {
        let generation = bumpDiscoveryGeneration()
        return await discoverSupportedPIDs(generation: generation, correlation: correlation)
    }

    private func discoverSupportedPIDs(
        generation: UInt64,
        correlation: DiagnosticCorrelation? = nil
    ) async -> PIDSupportResult {
        let startedAt = Date()
        let operationID = correlation?.operationIdentifier ?? "pid-discovery-\(UUID().uuidString)"
        let sessionID = correlation?.sessionIdentifier ?? "discovery-\(generation)"
        let effectiveCorrelation = correlation ?? DiagnosticCorrelation(
            sessionIdentifier: sessionID,
            operationIdentifier: operationID
        )
        recordLog(
            category: .obd,
            severity: .info,
            name: "pidDiscoveryStarted",
            message: "Начато обнаружение поддерживаемых PID.",
            sessionIdentifier: sessionID,
            operationIdentifier: operationID, correlation: effectiveCorrelation,
            metadata: ["ranges": "\(OBDPIDRange.allCases.count)"]
        )
        var supported = Set<UInt8>()
        var processed: [PIDRangeDiscovery] = []
        var unconfirmed = OBDPIDRange.allCases.map(\.commandString)
        var failure: PIDSupportFailure?
        var shouldStop = false

        guard isCurrentDiscoveryGeneration(generation) else {
            return stalePIDSupportResult(generation: generation)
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
                return stalePIDSupportResult(generation: generation)
            }

            let rawResponse: String
            do {
                rawResponse = try await session.send(
                    range.commandString,
                    correlation: effectiveCorrelation.withCommandIdentifier(range.commandString)
                )
            } catch {
                guard isCurrentDiscoveryGeneration(generation) else {
                    return stalePIDSupportResult(generation: generation)
                }
                failure = mappedPIDFailure(error, rawResponse: nil)
                recordLog(
                    category: .obd,
                    severity: .error,
                    name: "pidRangeRequestFailed",
                    message: DiagnosticLogSanitizer.text("Запрос диапазона PID завершился ошибкой: \(DiagnosticLogSanitizer.errorDescription(error))"),
                    sessionIdentifier: sessionID,
                    operationIdentifier: operationID,
                    commandIdentifier: range.commandString,
                    correlation: effectiveCorrelation,
                    errorClass: logErrorClass(for: error)
                )
                shouldStop = true
                break
            }

            guard isCurrentDiscoveryGeneration(generation) else {
                return stalePIDSupportResult(generation: generation)
            }

            let bitmap: OBDPIDBitmap
            do {
                bitmap = try OBDParser.supportedPIDBitmap(rawResponse, for: range)
            } catch {
                failure = mappedPIDFailure(error, rawResponse: rawResponse)
                recordLog(
                    category: .obd,
                    severity: .error,
                    name: "pidBitmapParseFailed",
                    message: DiagnosticLogSanitizer.text("Разбор bitmap диапазона PID завершился ошибкой: \(DiagnosticLogSanitizer.errorDescription(error))"),
                    sessionIdentifier: sessionID,
                    operationIdentifier: operationID,
                    commandIdentifier: range.commandString,
                    correlation: effectiveCorrelation,
                    rawResponse: rawResponse,
                    errorClass: .parser
                )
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
            recordLog(
                category: .obd,
                severity: .debug,
                name: "pidRangeDecoded",
                message: "Диапазон PID разобран успешно.",
                sessionIdentifier: sessionID,
                operationIdentifier: operationID,
                commandIdentifier: range.commandString,
                correlation: effectiveCorrelation,
                metadata: [
                    "supportedInRange": "\(bitmap.supportedPIDs.count)",
                    "hasNextRange": bitmap.hasNextRange ? "true" : "false"
                ],
                rawResponse: rawResponse
            )
            if !unconfirmed.isEmpty {
                unconfirmed.removeFirst()
            }
            if !bitmap.hasNextRange {
                shouldStop = true
            }
        }

        guard isCurrentDiscoveryGeneration(generation) else {
            return stalePIDSupportResult(generation: generation)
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
        recordLog(
            category: .obd,
            severity: state == .completed ? .info : .warning,
            name: "pidDiscoveryCompleted",
            message: "Обнаружение PID завершено: \(state.logIdentifier).",
            sessionIdentifier: sessionID,
            operationIdentifier: operationID, correlation: effectiveCorrelation,
            metadata: [
                "state": state.logIdentifier,
                "supported": "\(report.supportedPIDs.count)",
                "ranges": "\(report.processedRanges.count)"
            ]
        )
        return PIDSupportResult(report: report, log: log(from: report))
    }

    private func stalePIDSupportResult(generation: UInt64) -> PIDSupportResult {
        recordLog(
            category: .obd,
            severity: .debug,
            name: "staleDiscoveryRejected",
            message: "Результат обнаружения PID отклонён из-за смены сессии.",
            sessionIdentifier: "discovery-\(generation)",
            errorClass: .cancellation
        )
        return PIDSupportResult(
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

    func refreshLiveData(correlation: DiagnosticCorrelation? = nil) async throws -> LiveDataResult {
        let operationID = correlation?.operationIdentifier ?? "live-data-\(UUID().uuidString)"
        let sessionID = correlation?.sessionIdentifier ?? "session-\(discoveryGeneration)"
        let effectiveCorrelation = correlation ?? DiagnosticCorrelation(
            sessionIdentifier: sessionID,
            operationIdentifier: operationID
        )
        var readings: [OBDParameterID: PIDParameterReading] = [:]
        var lines = ["Данные обновлены."]
        recordLog(
            category: .obd,
            severity: .info,
            name: "liveDataRefreshStarted",
            message: "Начато чтение параметров двигателя.",
            operationIdentifier: operationID, correlation: effectiveCorrelation,
            metadata: ["parameters": "\(OBDMetadataCatalog.implemented.count)"]
        )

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
                recordLog(
                    category: .obd,
                    severity: .debug,
                    name: "liveParameterUnsupported",
                    message: reason,
                    operationIdentifier: operationID,
                    commandIdentifier: command,
                    correlation: effectiveCorrelation,
                    metadata: ["pid": hex(metadata.standard.pid)]
                )
            case .supported, .unknown, .notDiscovered, .discoveryIncomplete:
                do {
                    let response = try await session.send(
                        command,
                        correlation: effectiveCorrelation.withCommandIdentifier(command)
                    )
                    let decoded = try OBDLiveDataDecoder.decode(metadata: metadata, from: response)
                    reading = PIDParameterReading(
                        id: metadata.id,
                        metadata: metadata,
                        support: support,
                        read: .value(decoded)
                    )
                    lines.append("\(command): \(response) → \(String(format: "%g", decoded.value)) \(decoded.unit ?? "")")
                    recordLog(
                        category: .obd,
                        severity: .debug,
                        name: "liveParameterDecoded",
                        message: "Параметр разобран успешно.",
                        operationIdentifier: operationID,
                        commandIdentifier: command,
                        correlation: effectiveCorrelation,
                        metadata: ["pid": hex(metadata.standard.pid), "value": String(format: "%g", decoded.value)],
                        rawResponse: response
                    )
                } catch {
                    let reason = pidReadFailureDescription(error)
                    recordLog(
                        category: .obd,
                        severity: .warning,
                        name: "liveParameterReadFailed",
                        message: DiagnosticLogSanitizer.text(reason),
                        operationIdentifier: operationID,
                        commandIdentifier: command,
                        correlation: effectiveCorrelation,
                        metadata: ["pid": hex(metadata.standard.pid)],
                        errorClass: logErrorClass(for: error)
                    )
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
        recordLog(
            category: .obd,
            severity: .info,
            name: "liveDataRefreshCompleted",
            message: "Чтение параметров двигателя завершено.",
            operationIdentifier: operationID, correlation: effectiveCorrelation,
            metadata: ["parameters": "\(readings.count)"]
        )
        return LiveDataResult(snapshot: snapshot, log: DiagnosticLog(text: lines.joined(separator: "\n")))
    }

    func readCodes(correlation: DiagnosticCorrelation? = nil) async -> DTCResult {
        let startedAt = Date()
        let operationID = correlation?.operationIdentifier ?? "dtc-\(UUID().uuidString)"
        let sessionID = correlation?.sessionIdentifier ?? "session-\(discoveryGeneration)"
        let effectiveCorrelation = correlation ?? DiagnosticCorrelation(
            sessionIdentifier: sessionID,
            operationIdentifier: operationID
        )
        var states: [DTCCategory: DTCReadState] = Dictionary(
            uniqueKeysWithValues: DTCCategory.allCases.map { ($0, DTCReadState.notRead) }
        )
        var lines = ["Чтение DTC."]
        var categoryLogs: [DTCCategory: DiagnosticLog] = [:]
        var readAtByCategory: [DTCCategory: Date] = [:]
        recordLog(
            category: .obd,
            severity: .info,
            name: "dtcReadStarted",
            message: "Начато чтение кодов неисправностей.",
            operationIdentifier: operationID, correlation: effectiveCorrelation,
            metadata: ["services": "\(DTCService.allCases.count)"]
        )

        for service in DTCService.allCases {
            states[service.category] = .reading
            _ = await session.takeUnsolicitedFrames(
                after: service.rawValue,
                correlation: effectiveCorrelation.withCommandIdentifier(service.rawValue)
            )
            let line: String
            do {
                let response = try await session.send(
                    service.rawValue,
                    correlation: effectiveCorrelation.withCommandIdentifier(service.rawValue)
                )
                let additionalFrames = await session.takeUnsolicitedFrames(
                    after: service.rawValue,
                    correlation: effectiveCorrelation.withCommandIdentifier(service.rawValue)
                )
                let parsed = try DTCParser.parse(responses: [response] + additionalFrames, for: service)
                states[service.category] = parsed.codes.isEmpty ? .empty : .success(parsed.codes)
                line = "\(service.rawValue): \(parsed.rawResponses.joined(separator: " | ")) → \(dtcStateDescription(states[service.category] ?? .notRead))"
                readAtByCategory[service.category] = Date()
                recordLog(
                    category: .obd,
                    severity: .debug,
                    name: "dtcServiceDecoded",
                    message: "Сервис DTC разобран успешно.",
                    operationIdentifier: operationID,
                    commandIdentifier: service.rawValue,
                    correlation: effectiveCorrelation,
                    metadata: ["category": service.category.rawValue, "codes": "\(parsed.codes.count)"],
                    rawResponse: parsed.rawResponses.joined(separator: " | ")
                )
            } catch {
                _ = await session.takeUnsolicitedFrames(
                after: service.rawValue,
                correlation: effectiveCorrelation.withCommandIdentifier(service.rawValue)
            )
                let state = dtcState(from: error)
                states[service.category] = state
                line = "\(service.rawValue): ошибка чтения — \(dtcStateDescription(state))"
                recordLog(
                    category: .obd,
                    severity: .warning,
                    name: "dtcServiceFailed",
                    message: DiagnosticLogSanitizer.text(line),
                    operationIdentifier: operationID,
                    commandIdentifier: service.rawValue,
                    correlation: effectiveCorrelation,
                    metadata: ["category": service.category.rawValue],
                    errorClass: logErrorClass(for: error)
                )
            }
            categoryLogs[service.category] = DiagnosticLog(text: line)
            lines.append(line)
        }

        recordLog(
            category: .obd,
            severity: .info,
            name: "dtcReadCompleted",
            message: "Чтение кодов неисправностей завершено.",
            operationIdentifier: operationID, correlation: effectiveCorrelation,
            metadata: ["services": "\(DTCService.allCases.count)"]
        )
        return DTCResult(
            states: states,
            readAt: startedAt,
            log: DiagnosticLog(text: lines.joined(separator: "\n")),
            logs: categoryLogs,
            readAtByCategory: readAtByCategory
        )
    }

    func readFreezeFrame(frame: UInt8, correlation: DiagnosticCorrelation? = nil) async -> FreezeFrameResult {
        let startedAt = Date()
        let operationID = correlation?.operationIdentifier ?? "freeze-frame-\(UUID().uuidString)"
        let sessionID = correlation?.sessionIdentifier ?? "session-\(discoveryGeneration)"
        let effectiveCorrelation = correlation ?? DiagnosticCorrelation(
            sessionIdentifier: sessionID,
            operationIdentifier: operationID
        )
        var lines = ["Чтение freeze frame, кадр \(frame)."]
        recordLog(
            category: .obd,
            severity: .info,
            name: "freezeFrameReadStarted",
            message: "Начато чтение freeze frame.",
            operationIdentifier: operationID, correlation: effectiveCorrelation,
            metadata: ["frame": "\(frame)"]
        )

        do {
            let supportCommand = FreezeFrameCommand.make(pid: .supportedPIDs, frame: frame)
            let supportResponse = try await sendFreezeFrame(
                supportCommand,
                pid: FreezeFramePID.supportedPIDs.rawValue,
                frame: frame,
                correlation: effectiveCorrelation.withCommandIdentifier(supportCommand)
            )
            let supportedPIDs = try FreezeFrameParser.supportedPIDs(from: supportResponse)
            lines.append("\(supportCommand): \(supportResponse.rawResponse) → PID Mode 02: \(supportedPIDs.sorted().map { hex($0) }.joined(separator: ", "))")
            recordLog(
                category: .obd,
                severity: .debug,
                name: "freezeFrameBitmapDecoded",
                message: "Bitmap Mode 02 разобран успешно.",
                operationIdentifier: operationID,
                commandIdentifier: supportCommand,
                correlation: effectiveCorrelation,
                metadata: ["frame": "\(frame)", "supported": "\(supportedPIDs.count)"],
                rawResponse: supportResponse.rawResponse
            )

            let dtcCommand = FreezeFrameCommand.make(pid: .triggeringDTC, frame: frame)
            let dtcResponse = try await sendFreezeFrame(
                dtcCommand,
                pid: FreezeFramePID.triggeringDTC.rawValue,
                frame: frame,
                correlation: effectiveCorrelation.withCommandIdentifier(dtcCommand)
            )
            let dtc: DiagnosticCode?
            do {
                dtc = try FreezeFrameParser.triggeringDTC(from: dtcResponse)
            } catch {
                let state = freezeFrameState(from: error)
                lines.append("\(dtcCommand): ошибка разбора DTC — \(freezeFrameStateDescription(state))")
                recordLog(
                    category: .obd,
                    severity: .warning,
                    name: "freezeFrameTriggerDTCDecodeFailed",
                    message: DiagnosticLogSanitizer.text(lines.last ?? "Ошибка разбора DTC freeze frame."),
                    operationIdentifier: operationID,
                    commandIdentifier: dtcCommand,
                    correlation: effectiveCorrelation,
                    rawResponse: dtcResponse.rawResponse,
                    errorClass: .parser
                )
                return FreezeFrameResult(
                    state: state,
                    log: DiagnosticLog(text: lines.joined(separator: "\n")),
                    readAt: startedAt
                )
            }
            guard let dtc = dtc else {
                let state = FreezeFrameReadState.noFrame(frame)
                lines.append("\(dtcCommand): \(dtcResponse.rawResponse) → кадр не содержит DTC")
                recordLog(
                    category: .obd,
                    severity: .info,
                    name: "freezeFrameNoTriggeringDTC",
                    message: "Кадр не содержит DTC.",
                    operationIdentifier: operationID,
                    commandIdentifier: dtcCommand,
                    correlation: effectiveCorrelation,
                    metadata: ["frame": "\(frame)"],
                    rawResponse: dtcResponse.rawResponse
                )
                return FreezeFrameResult(
                    state: state,
                    log: DiagnosticLog(text: lines.joined(separator: "\n")),
                    readAt: startedAt
                )
            }
            lines.append("\(dtcCommand): \(dtcResponse.rawResponse) → \(dtc.code)")
            recordLog(
                category: .obd,
                severity: .debug,
                name: "freezeFrameTriggerDTCDecoded",
                message: "DTC freeze frame разобран успешно.",
                operationIdentifier: operationID,
                commandIdentifier: dtcCommand,
                correlation: effectiveCorrelation,
                metadata: ["frame": "\(frame)", "code": dtc.code],
                rawResponse: dtcResponse.rawResponse
            )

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
                        frame: frame,
                        correlation: effectiveCorrelation.withCommandIdentifier(command)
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
                    recordLog(
                        category: .obd,
                        severity: .debug,
                        name: "freezeFrameParameterDecoded",
                        message: "Параметр freeze frame разобран успешно.",
                        operationIdentifier: operationID,
                        commandIdentifier: command,
                        correlation: effectiveCorrelation,
                        metadata: ["frame": "\(frame)", "pid": hex(pid), "value": String(format: "%g", value.value)],
                        rawResponse: response.rawResponse
                    )
                } catch {
                    let readState = freezeFrameParameterState(from: error)
                    parameters[id] = FreezeFrameParameter(
                        id: id,
                        pid: pid,
                        metadata: metadata,
                        support: .supported,
                        read: readState
                    )
                    lines.append("\(command): ошибка чтения — \(DiagnosticLogSanitizer.errorDescription(error))")
                    recordLog(
                        category: .obd,
                        severity: .warning,
                        name: "freezeFrameParameterFailed",
                        message: DiagnosticLogSanitizer.text(lines.last ?? "Ошибка чтения параметра freeze frame."),
                        operationIdentifier: operationID,
                        commandIdentifier: command,
                        correlation: effectiveCorrelation,
                        metadata: ["frame": "\(frame)", "pid": hex(pid)],
                        errorClass: logErrorClass(for: error)
                    )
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
            recordLog(
                category: .obd,
                severity: .info,
                name: "freezeFrameReadCompleted",
                message: "Чтение freeze frame завершено успешно.",
                operationIdentifier: operationID, correlation: effectiveCorrelation,
                metadata: ["frame": "\(frame)", "parameters": "\(parameters.count)"]
            )
            return FreezeFrameResult(
                state: .success(snapshot),
                log: DiagnosticLog(text: lines.joined(separator: "\n")),
                readAt: startedAt
            )
        } catch {
            let state = freezeFrameState(from: error)
            lines.append("ошибка чтения — \(freezeFrameStateDescription(state))")
            recordLog(
                category: .obd,
                severity: .error,
                name: "freezeFrameReadFailed",
                message: DiagnosticLogSanitizer.text(lines.last ?? "Ошибка чтения freeze frame."),
                operationIdentifier: operationID, correlation: effectiveCorrelation,
                metadata: ["frame": "\(frame)"],
                errorClass: logErrorClass(for: error)
            )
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
        frame: UInt8,
        correlation: DiagnosticCorrelation? = nil
    ) async throws -> FreezeFrameParsedResponse {
        _ = await session.takeUnsolicitedFrames(after: command, correlation: correlation)
        do {
            let response = try await session.send(command, correlation: correlation)
            let additionalFrames = await session.takeUnsolicitedFrames(after: command, correlation: correlation)
            return try FreezeFrameParser.parse(
                responses: [response] + additionalFrames,
                expectingPID: pid,
                frame: frame
            )
        } catch {
            _ = await session.takeUnsolicitedFrames(after: command, correlation: correlation)
            throw error
        }
    }

    private func freezeFrameState(from error: Error) -> FreezeFrameReadState {
        if let decodeError = error as? FreezeFrameDecoderError {
            return .failed(.invalidResponse(DiagnosticLogSanitizer.errorDescription(decodeError)))
        }
        if let decodeError = error as? OBDLiveDataDecoderError {
            return .failed(.invalidResponse(DiagnosticLogSanitizer.errorDescription(decodeError)))
        }
        if let parseError = error as? FreezeFrameParseError {
            switch parseError {
            case .noData:
                return .unavailable("NO DATA")
            case .adapterError(let message):
                return .failed(.adapter(DiagnosticLogSanitizer.text(message)))
            case .negativeResponse(let nrc):
                if let nrc, [0x11, 0x22, 0x31].contains(nrc) {
                    return .unavailable(DiagnosticLogSanitizer.errorDescription(parseError))
                }
                return .failed(.invalidResponse(DiagnosticLogSanitizer.errorDescription(parseError)))
            case .multipleResponses:
                return .failed(.invalidResponse("несколько ответов ECU; ответы не объединены"))
            case .malformed, .wrongService, .wrongPID, .wrongFrame, .invalidPayloadLength:
                return .failed(.invalidResponse(DiagnosticLogSanitizer.errorDescription(parseError)))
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
        case .failed(let failure): return "ошибка: \(DiagnosticLogSanitizer.errorDescription(failure))"
        }
    }

    private func freezeFrameParameterState(from error: Error) -> FreezeFrameParameterReadState {
        switch freezeFrameState(from: error) {
        case .unavailable(let reason):
            return .unavailable(reason)
        case .failed(let failure):
            return .failed(DiagnosticLogSanitizer.errorDescription(failure))
        case .notRead, .reading, .noFrame, .success:
            return .failed(DiagnosticLogSanitizer.errorDescription(error))
        }
    }

    private func dtcState(from error: Error) -> DTCReadState {
        if let failure = error as? DiagnosticFailure { return .failed(failure) }

        if let failure = error as? DTCParseError {
            switch failure {
            case .noData:
                return .unavailable("NO DATA")
            case .adapterError(let message):
                return .failed(.adapter(DiagnosticLogSanitizer.text(message)))
            case .negativeResponse(let nrc):
                let suffix = nrc.map { String(format: " NRC %02X", $0) } ?? ""
                return .failed(.invalidResponse("отрицательный ответ\(suffix)"))
            case .multipleResponses:
                return .failed(.invalidResponse("несколько ответов ECU; ответы не объединены"))
            case .invalidHex, .incompleteResponse, .wrongService, .dtcCountMismatch,
                 .oddPayloadLength, .truncatedDTC:
                return .failed(.invalidResponse(DiagnosticLogSanitizer.errorDescription(failure)))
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
                return .failed(.transport(DiagnosticLogSanitizer.text(message)))
            case .bufferOverflow:
                return .failed(.transport(DiagnosticLogSanitizer.errorDescription(failure)))
            case .adapterError(let message):
                return .failed(.adapter(DiagnosticLogSanitizer.text(message)))
            case .noData:
                return .unavailable("NO DATA")
            case .emptyResponse, .negativeResponse, .multipleResponses, .unexpectedResponse, .invalidCommand:
                return .failed(.invalidResponse(DiagnosticLogSanitizer.errorDescription(failure)))
            }
        }

        return .failed(.transport(DiagnosticLogSanitizer.errorDescription(error)))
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
        case .failed(let failure): return "ошибка: \(DiagnosticLogSanitizer.errorDescription(failure))"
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
            adapterIdentification: report.adapterIdentification.map(DiagnosticLogSanitizer.text),
            protocolBefore: report.protocolBefore.map(DiagnosticLogSanitizer.text),
            protocolAfter: report.protocolAfter.map(DiagnosticLogSanitizer.text),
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
        case .adapterTimeout(let message): return .adapterTimeout(DiagnosticLogSanitizer.text(message))
        case .commandTimeout(let message): return .commandTimeout(DiagnosticLogSanitizer.text(message))
        case .connectionFailure(let message): return .connectionFailure(DiagnosticLogSanitizer.text(message))
        case .adapterRejected(let message): return .adapterRejected(DiagnosticLogSanitizer.text(message))
        case .unableToConnect(let message): return .unableToConnect(DiagnosticLogSanitizer.text(message))
        case .canError(let message): return .canError(DiagnosticLogSanitizer.text(message))
        case .busInitError(let message): return .busInitError(DiagnosticLogSanitizer.text(message))
        case .noData: return .noData
        case .malformedResponse(let message): return .malformedResponse(DiagnosticLogSanitizer.text(message))
        case .negativeResponse(let message): return .negativeResponse(DiagnosticLogSanitizer.text(message))
        case .emptyResponse: return .emptyResponse
        case .multipleResponses(let message): return .multipleResponses(DiagnosticLogSanitizer.text(message))
        case .cancellation: return .cancellation
        case .unknown(let message): return .unknown(DiagnosticLogSanitizer.text(message))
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
            return DiagnosticLogSanitizer.errorDescription(failure)
        }
        return DiagnosticLogSanitizer.errorDescription(error)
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
        ] + ranges + (report.failure.map { ["Ошибка поиска PID: \(DiagnosticLogSanitizer.text($0.description))"] } ?? [])
        return DiagnosticLog(text: lines.joined(separator: "\n"))
    }

    private func pidStateDescription(_ state: PIDSupportState) -> String {
        switch state {
        case .notDiscovered: return "не выполнялся"
        case .discovering: return "выполняется"
        case .completed: return "завершён"
        case .partiallyDiscovered(let failure): return "частично: \(DiagnosticLogSanitizer.text(failure.description))"
        case .failed(let failure): return "ошибка: \(DiagnosticLogSanitizer.text(failure.description))"
        }
    }

    private func mappedPIDFailure(_ error: Error, rawResponse: String?) -> PIDSupportFailure {
        if let failure = error as? OBDPIDBitmapError {
            switch failure {
            case .noData: return .noData(rawResponse)
            case .negativeResponse: return .negativeResponse(rawResponse)
            case .emptyResponse: return .malformedResponse("пустой ответ адаптера")
            case .multipleResponses: return .malformedResponse("несколько ответов ECU")
            case .malformedResponse(let message): return .malformedResponse(DiagnosticLogSanitizer.text(message))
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
            case .negativeResponse(let response): return .negativeResponse(rawResponse ?? response)
            case .timeout(let message): return .timeout(DiagnosticLogSanitizer.text(message))
            case .cancelled: return .cancellation
            case .connectionFailed(let message): return .connection(DiagnosticLogSanitizer.text(message))
            case .adapterError(let message): return .adapter(DiagnosticLogSanitizer.text(message))
            case .multipleResponses: return .malformedResponse("несколько ответов ECU")
            case .unexpectedResponse(let message): return .malformedResponse(DiagnosticLogSanitizer.text(message))
            case .emptyResponse: return .malformedResponse("пустой ответ адаптера")
            case .notConnected, .disconnected, .invalidAddress, .bufferOverflow:
                return .connection(DiagnosticLogSanitizer.errorDescription(failure))
            case .invalidCommand, .commandInProgress, .queueFull, .connectInProgress:
                return .adapter(DiagnosticLogSanitizer.errorDescription(failure))
            }
        }

        if let failure = error as? OBDParseError {
            switch failure {
            case .noData: return .noData(rawResponse)
            case .negativeResponse: return .negativeResponse(rawResponse)
            case .multipleResponses: return .malformedResponse("несколько ответов ECU")
            case .adapterError(let message): return .adapter(DiagnosticLogSanitizer.text(message))
            case .invalidHex, .incompleteResponse, .dtcCountMismatch:
                return .malformedResponse(DiagnosticLogSanitizer.errorDescription(failure))
            }
        }

        return .unknown(DiagnosticLogSanitizer.errorDescription(error))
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
                return .transport(DiagnosticLogSanitizer.text(message))
            case .bufferOverflow:
                return .transport(DiagnosticLogSanitizer.errorDescription(error))
            case .adapterError(let message):
                return .adapter(DiagnosticLogSanitizer.text(message))
            case .noData:
                return .adapter(DiagnosticLogSanitizer.errorDescription(error))
            case .unexpectedResponse(let message):
                return .invalidResponse(DiagnosticLogSanitizer.text(message))
            case .emptyResponse, .negativeResponse, .multipleResponses, .invalidCommand:
                return .invalidResponse(DiagnosticLogSanitizer.errorDescription(error))
            }
        }

        if let error = error as? OBDParseError {
            switch error {
            case .adapterError(let message):
                return .adapter(DiagnosticLogSanitizer.text(message))
            case .noData:
                return .adapter(DiagnosticLogSanitizer.errorDescription(error))
            case .invalidHex, .incompleteResponse, .multipleResponses, .negativeResponse, .dtcCountMismatch:
                return .invalidResponse(DiagnosticLogSanitizer.errorDescription(error))
            }
        }

        return .transport(DiagnosticLogSanitizer.errorDescription(error))
    }
}
