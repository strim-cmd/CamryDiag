import Foundation

struct DiagnosticReportInputs: Equatable, Sendable {
    let sessionStartedAt: Date
    let generatedAt: Date
    let connection: DiagnosticConnectionState
    let initialization: AdapterInitializationReport?
    let initializationInProgress: Bool
    let initializationLog: DiagnosticLog?
    let pidSupport: PIDSupportReport?
    let cachedPIDSupport: PIDSupportReport?
    let pidDiscoveryInProgress: Bool
    let pidLog: DiagnosticLog?
    let liveData: LiveDataResult?
    let liveDataInProgress: Bool
    let dtc: DTCResult?
    let freezeFrame: FreezeFrameResult?

    init(
        sessionStartedAt: Date? = nil,
        generatedAt: Date? = nil,
        connection: DiagnosticConnectionState = DiagnosticConnectionState(isConnected: false, status: "Не подключено"),
        initialization: AdapterInitializationReport? = nil,
        initializationInProgress: Bool = false,
        initializationLog: DiagnosticLog? = nil,
        pidSupport: PIDSupportReport? = nil,
        cachedPIDSupport: PIDSupportReport? = nil,
        pidDiscoveryInProgress: Bool = false,
        pidLog: DiagnosticLog? = nil,
        liveData: LiveDataResult? = nil,
        liveDataInProgress: Bool = false,
        dtc: DTCResult? = nil,
        freezeFrame: FreezeFrameResult? = nil
    ) {
        let now = Date()
        self.sessionStartedAt = sessionStartedAt ?? now
        self.generatedAt = generatedAt ?? now
        self.connection = connection
        self.initialization = initialization
        self.initializationInProgress = initializationInProgress
        self.initializationLog = initializationLog
        self.pidSupport = pidSupport
        self.cachedPIDSupport = cachedPIDSupport
        self.pidDiscoveryInProgress = pidDiscoveryInProgress
        self.pidLog = pidLog
        self.liveData = liveData
        self.liveDataInProgress = liveDataInProgress
        self.dtc = dtc
        self.freezeFrame = freezeFrame
    }
}

protocol DiagnosticReportBuilding: Sendable {
    func makeReport(from inputs: DiagnosticReportInputs) -> DiagnosticReport
}

struct DiagnosticReportBuilder: DiagnosticReportBuilding {
    func makeReport(from inputs: DiagnosticReportInputs) -> DiagnosticReport {
        let initialization = makeInitialization(inputs.initialization, inProgress: inputs.initializationInProgress)
        let currentPIDSupport = inputs.pidDiscoveryInProgress ? nil : inputs.pidSupport
        let visibleCache = inputs.pidDiscoveryInProgress ? nil : inputs.cachedPIDSupport
        let pidDiscovery = makePIDDiscovery(
            currentPIDSupport,
            cached: visibleCache,
            inProgress: inputs.pidDiscoveryInProgress
        )
        let liveData = makeLiveData(
            inputs.liveData,
            pidSupport: currentPIDSupport ?? visibleCache,
            inProgress: inputs.liveDataInProgress
        )
        let dtc = makeDTC(inputs.dtc)
        let freezeFrame = makeFreezeFrame(inputs.freezeFrame)

        return DiagnosticReport(
            session: DiagnosticSessionInformation(
                startedAt: inputs.sessionStartedAt,
                generatedAt: inputs.generatedAt,
                connection: DiagnosticReportConnectionState(
                    isConnected: inputs.connection.isConnected,
                    status: inputs.connection.status
                ),
                adapterIdentification: initialization.adapterIdentification,
                protocolBefore: initialization.protocolBefore,
                protocolAfter: initialization.protocolAfter,
                ecuIdentifier: nil
            ),
            initialization: initialization,
            pidDiscovery: pidDiscovery,
            liveData: liveData,
            dtc: dtc,
            freezeFrame: freezeFrame,
            issues: makeIssues(
                initialization: initialization,
                pidDiscovery: pidDiscovery,
                liveData: liveData,
                dtc: dtc,
                freezeFrame: freezeFrame
            ),
            logs: makeLogs(from: inputs)
        )
    }

    private func makeInitialization(
        _ report: AdapterInitializationReport?,
        inProgress: Bool
    ) -> DiagnosticReportELMInitialization {
        guard let report else {
            return DiagnosticReportELMInitialization(
                state: inProgress ? .initializing : .notInitialized,
                status: inProgress ? .inProgress : .notAttempted,
                adapterIdentification: nil,
                protocolBefore: nil,
                protocolAfter: nil,
                ecuCommunication: .notChecked,
                ecuRawResponse: nil,
                failure: nil,
                commands: [],
                transcript: [],
                startedAt: nil,
                finishedAt: nil
            )
        }

        return DiagnosticReportELMInitialization(
            state: report.state,
            status: initializationStatus(report.state),
            adapterIdentification: report.adapterIdentification.map(DiagnosticLogSanitizer.text),
            protocolBefore: report.protocolBefore.map(DiagnosticLogSanitizer.text),
            protocolAfter: report.protocolAfter.map(DiagnosticLogSanitizer.text),
            ecuCommunication: report.ecuCommunication,
            ecuRawResponse: report.ecuRawResponse.map(DiagnosticLogSanitizer.rawPayload),
            failure: report.failure,
            commands: report.commands.map { command in
                AdapterInitializationCommandResult(
                    sequence: command.sequence,
                    command: command.command,
                    rawResponses: command.rawResponses.map(DiagnosticLogSanitizer.rawPayload),
                    outcome: command.outcome
                )
            },
            transcript: report.transcript.map { entry in
                AdapterTranscriptEntry(
                    command: entry.command,
                    rawResponses: entry.rawResponses.map(DiagnosticLogSanitizer.rawPayload)
                )
            },
            startedAt: report.startedAt,
            finishedAt: report.finishedAt
        )
    }

    private func makePIDDiscovery(
        _ report: PIDSupportReport?,
        cached: PIDSupportReport?,
        inProgress: Bool
    ) -> DiagnosticReportPIDDiscovery {
        let current: PIDSupportReport
        if let report {
            current = report
        } else if inProgress {
            current = PIDSupportReport(
                state: .discovering,
                supportedPIDs: [],
                processedRanges: [],
                unconfirmedRanges: [],
                failure: nil,
                discoveredAt: nil
            )
        } else {
            current = .notDiscovered
        }
        return DiagnosticReportPIDDiscovery(
            state: current.state,
            status: pidStatus(current.state),
            supportedPIDs: current.supportedPIDs,
            processedRanges: current.processedRanges,
            unconfirmedRanges: current.unconfirmedRanges,
            failure: current.failure,
            discoveredAt: current.discoveredAt,
            cache: DiagnosticReportPIDCache(
                hasCachedReport: cached != nil,
                state: cached?.state,
                supportedPIDCount: cached?.supportedPIDs.count
            )
        )
    }

    private func makeLiveData(
        _ result: LiveDataResult?,
        pidSupport: PIDSupportReport?,
        inProgress: Bool
    ) -> DiagnosticReportLiveData {
        let parameters = OBDParameterID.allCases.compactMap { id -> DiagnosticReportLiveParameter? in
            guard let metadata = OBDMetadataCatalog.metadata(for: id) else { return nil }
            let reading = result?.snapshot.parameters[id]
            let support = reading?.support ?? pidSupport?.supportStatus(for: metadata.standard.pid) ?? .notDiscovered
            let read = reading?.read
            let decoded: OBDDecodedValue?
            if !inProgress, case .value(let value) = read {
                decoded = value
            } else {
                decoded = nil
            }

            let status: DiagnosticReportStatus
            if inProgress {
                status = .inProgress
            } else if result != nil, let read {
                status = liveParameterStatus(support: support, read: read)
            } else {
                status = .notAttempted
            }

            return DiagnosticReportLiveParameter(
                id: parameterID(id),
                name: metadata.presentation.displayName,
                command: metadata.technical.command,
                pid: metadata.standard.pid,
                value: decoded?.value,
                unit: decoded?.unit ?? (decoded == nil ? nil : metadata.standard.unit),
                receivedAt: decoded?.decodedAt,
                status: status,
                support: support,
                read: inProgress ? nil : read
            )
        }

        let status: DiagnosticReportStatus
        if inProgress {
            status = .inProgress
        } else if result == nil {
            status = .notAttempted
        } else {
            status = liveDataStatus(parameters)
        }

        return DiagnosticReportLiveData(
            status: status,
            parameters: parameters,
            readAt: inProgress ? nil : parameters.compactMap(\.receivedAt).max()
        )
    }

    private func makeDTC(_ result: DTCResult?) -> DiagnosticReportDTCData {
        let categories = DTCCategory.allCases.map { category -> DiagnosticReportDTC in
            guard let result else {
                return DiagnosticReportDTC(
                    category: category,
                    status: .notAttempted,
                    codes: [],
                    count: 0,
                    readAt: nil
                )
            }

            let state = result[category]
            let codes = state.codes
            let timestamp: Date?
            switch state {
            case .success, .empty:
                timestamp = result.readAtByCategory?[category] ?? result.readAt
            case .notRead, .reading, .unavailable, .failed:
                timestamp = nil
            }

            return DiagnosticReportDTC(
                category: category,
                status: dtcStatus(state),
                codes: codes,
                count: codes.count,
                readAt: timestamp
            )
        }

        return DiagnosticReportDTCData(
            status: dtcDataStatus(categories, hasResult: result != nil),
            readAt: result?.readAt,
            categories: categories
        )
    }

    private func makeFreezeFrame(_ result: FreezeFrameResult?) -> DiagnosticReportFreezeFrame {
        guard let result else {
            return DiagnosticReportFreezeFrame(
                support: .unconfirmed,
                status: .notAttempted,
                supportedPIDs: [],
                frame: nil,
                dtc: nil,
                source: nil,
                parameters: [],
                receivedAt: nil,
                readAt: nil,
                error: nil
            )
        }

        let support: FreezeFrameSupportStatus
        let status: DiagnosticReportStatus
        let frame: UInt8?
        let dtc: DiagnosticCode?
        let source: DTCSource?
        let supportedPIDs: [UInt8]
        let parameters: [DiagnosticReportFreezeFrameParameter]
        let receivedAt: Date?
        let error: String?

        switch result.state {
        case .success(let snapshot):
            support = freezeFrameSupport(from: snapshot)
            frame = snapshot.frame
            dtc = snapshot.dtc
            source = snapshot.source
            supportedPIDs = snapshot.supportedPIDs.sorted()
            parameters = OBDParameterID.allCases.compactMap { id in
                guard let parameter = snapshot.parameters[id] else { return nil }
                let decoded: FreezeFrameValue?
                if case .success(let value) = parameter.read {
                    decoded = value
                } else {
                    decoded = nil
                }
                return DiagnosticReportFreezeFrameParameter(
                    id: parameterID(id),
                    name: parameter.displayName,
                    pid: parameter.pid,
                    frame: decoded?.frame,
                    value: decoded?.value,
                    unit: decoded?.unit,
                    receivedAt: decoded?.decodedAt,
                    status: freezeFrameParameterStatus(support: parameter.support, read: parameter.read),
                    support: parameter.support,
                    read: parameter.read
                )
            }
            receivedAt = snapshot.receivedAt
            let decodedCount = parameters.filter { $0.value != nil }.count
            let aggregateReason = freezeFrameAggregateReason(parameters, decodedCount: decodedCount)
            if decodedCount == parameters.count && decodedCount > 0 {
                status = .success
                error = nil
            } else if decodedCount > 0 {
                status = .unknown(aggregateReason)
                error = aggregateReason
            } else {
                status = .unavailable(aggregateReason ?? "Нет подтверждённых значений Mode 02")
                error = aggregateReason
            }
        case .noFrame(let requestedFrame):
            support = .unconfirmed
            status = .unavailable("Кадр \(requestedFrame) не содержит сохранённых данных")
            frame = requestedFrame
            dtc = nil
            source = nil
            supportedPIDs = []
            parameters = []
            receivedAt = nil
            error = "Кадр \(requestedFrame) не содержит сохранённых данных"
        case .unavailable(let reason):
            support = .unconfirmed
            status = .unavailable(reason)
            frame = nil
            dtc = nil
            source = nil
            supportedPIDs = []
            parameters = []
            receivedAt = nil
            error = reason
        case .failed(let failure):
            support = .unconfirmed
            status = .readFailed(failure.errorDescription ?? failure.localizedDescription)
            frame = nil
            dtc = nil
            source = nil
            supportedPIDs = []
            parameters = []
            receivedAt = nil
            error = failure.errorDescription ?? failure.localizedDescription
        case .notRead, .reading:
            support = .unconfirmed
            status = isReading(result.state) ? .inProgress : .notAttempted
            frame = nil
            dtc = nil
            source = nil
            supportedPIDs = []
            parameters = []
            receivedAt = nil
            error = nil
        }

        return DiagnosticReportFreezeFrame(
            support: support,
            status: status,
            supportedPIDs: supportedPIDs,
            frame: frame,
            dtc: dtc,
            source: source,
            parameters: parameters,
            receivedAt: receivedAt,
            readAt: result.readAt,
            error: error
        )
    }

    private func initializationStatus(_ state: AdapterInitializationState) -> DiagnosticReportStatus {
        switch state {
        case .notInitialized: return .notAttempted
        case .initializing: return .inProgress
        case .initialized: return .success
        case .partiallyInitialized(let failure): return .unknown(failure.description)
        case .adapterError(let failure), .ecuCommunicationUnavailable(let failure), .failed(let failure):
            return .readFailed(failure.description)
        }
    }

    private func pidStatus(_ state: PIDSupportState) -> DiagnosticReportStatus {
        switch state {
        case .notDiscovered: return .notAttempted
        case .discovering: return .inProgress
        case .completed: return .success
        case .partiallyDiscovered(let failure): return .unknown(failure.description)
        case .failed(let failure): return .readFailed(failure.description)
        }
    }

    private func liveParameterStatus(support: PIDSupportStatus, read: PIDReadState) -> DiagnosticReportStatus {
        switch read {
        case .value: return .success
        case .readError(let reason): return .readFailed(reason)
        case .unavailable(let reason): return .unavailable(reason)
        case .notRequested:
            switch support {
            case .supported: return .notAttempted
            case .unsupported: return .unavailable("PID не подтверждён поддерживаемым.")
            case .unknown, .notDiscovered: return .notAttempted
            case .discoveryIncomplete(let failure): return .unknown(failure.description)
            }
        }
    }

    private func liveDataStatus(_ parameters: [DiagnosticReportLiveParameter]) -> DiagnosticReportStatus {
        guard !parameters.isEmpty else { return .notAttempted }
        if let status = parameters.first(where: { isReadFailed($0.status) })?.status,
           let reason = status.reason {
            return .readFailed(reason)
        }
        if parameters.contains(where: { isInProgress($0.status) }) { return .inProgress }
        if parameters.contains(where: { $0.value != nil }) { return .success }
        if parameters.allSatisfy({ $0.status == .notAttempted }) { return .notAttempted }
        if let reason = parameters.first(where: { isUnavailable($0.status) })?.status.reason {
            return .unavailable(reason)
        }
        if let status = parameters.first(where: { isUnknown($0.status) }), let reason = status.status.reason {
            return .unknown(reason)
        }
        return .unknown(nil)
    }

    private func dtcStatus(_ state: DTCReadState) -> DiagnosticReportStatus {
        switch state {
        case .notRead: return .notAttempted
        case .reading: return .inProgress
        case .success(let codes): return codes.isEmpty ? .noErrors : .success
        case .empty: return .noErrors
        case .unavailable(let reason): return .unavailable(reason)
        case .failed(let failure): return .readFailed(failure.errorDescription ?? failure.localizedDescription)
        }
    }

    private func dtcDataStatus(_ categories: [DiagnosticReportDTC], hasResult: Bool) -> DiagnosticReportStatus {
        guard hasResult else { return .notAttempted }
        let attempted = categories.filter { $0.status != .notAttempted }
        guard !attempted.isEmpty else { return .notAttempted }

        if let status = attempted.first(where: { isReadFailed($0.status) })?.status,
           let reason = status.reason {
            return .readFailed(reason)
        }
        if attempted.contains(where: { isInProgress($0.status) }) { return .inProgress }
        if attempted.allSatisfy({ $0.status == .noErrors }) { return .noErrors }
        if categories.allSatisfy({ $0.status == .noErrors || $0.status == .success }) { return .success }
        if attempted.count < categories.count {
            return .unknown("Прочитано \(attempted.count) из \(categories.count) категорий DTC")
        }
        if let status = attempted.first(where: { isUnavailable($0.status) })?.status,
           let reason = status.reason {
            return .unavailable(reason)
        }
        if let status = attempted.first(where: { isUnknown($0.status) })?.status,
           let reason = status.reason {
            return .unknown(reason)
        }
        return .unknown(nil)
    }

    private func freezeFrameSupport(from snapshot: FreezeFrameSnapshot) -> FreezeFrameSupportStatus {
        let hasDecodedValue = snapshot.parameters.values.contains {
            if case .success = $0.read { return true }
            return false
        }
        if hasDecodedValue || !snapshot.supportedPIDs.isEmpty { return .supported }
        if !snapshot.rawSupportResponse.isEmpty { return .unsupported }
        return .unconfirmed
    }

    private func freezeFrameAggregateReason(
        _ parameters: [DiagnosticReportFreezeFrameParameter],
        decodedCount: Int
    ) -> String? {
        if let reason = parameters.first(where: { isReadFailed($0.status) })?.status.reason {
            return reason
        }
        if let reason = parameters.first(where: { isUnavailable($0.status) })?.status.reason {
            return reason
        }
        if decodedCount < parameters.count {
            return "Прочитано \(decodedCount) из \(parameters.count) параметров Mode 02"
        }
        return nil
    }

    private func freezeFrameParameterStatus(
        support: FreezeFrameSupportStatus,
        read: FreezeFrameParameterReadState
    ) -> DiagnosticReportStatus {
        switch read {
        case .success: return .success
        case .unavailable(let reason): return .unavailable(reason)
        case .failed(let reason): return .readFailed(reason)
        case .notRead:
            switch support {
            case .supported: return .notAttempted
            case .unsupported: return .unavailable("PID Mode 02 не поддерживается.")
            case .unknown, .unconfirmed: return .unknown("Поддержка PID Mode 02 не подтверждена.")
            }
        }
    }

    private func makeIssues(
        initialization: DiagnosticReportELMInitialization,
        pidDiscovery: DiagnosticReportPIDDiscovery,
        liveData: DiagnosticReportLiveData,
        dtc: DiagnosticReportDTCData,
        freezeFrame: DiagnosticReportFreezeFrame
    ) -> [DiagnosticReportIssue] {
        var issues: [DiagnosticReportIssue] = []
        var seenInitializationFailures = Set<String>()

        func appendInitializationIssue(canonical: String, status: DiagnosticReportStatus, source: String) {
            guard seenInitializationFailures.insert(canonical).inserted else { return }
            appendIssue(&issues, stage: .initialization, status: status, source: source)
        }

        if let failure = initialization.failure {
            switch initialization.state {
            case .partiallyInitialized:
                appendInitializationIssue(
                    canonical: failure.description,
                    status: .unknown(withRaw(failure.description, initialization.ecuRawResponse)),
                    source: "AdapterInitializationReport.state"
                )
            case .adapterError, .ecuCommunicationUnavailable, .failed:
                appendInitializationIssue(
                    canonical: failure.description,
                    status: .readFailed(withRaw(failure.description, initialization.ecuRawResponse)),
                    source: "AdapterInitializationReport.state"
                )
            case .notInitialized, .initializing, .initialized:
                break
            }
        }

        switch initialization.ecuCommunication {
        case .responded, .notChecked:
            break
        case .noData:
            let canonical = "NO DATA"
            appendInitializationIssue(
                canonical: canonical,
                status: .unknown(withRaw(canonical, initialization.ecuRawResponse)),
                source: "AdapterInitializationReport.ecuCommunication"
            )
        case .negativeResponse:
            let canonical = "Отрицательный ответ ECU"
            appendInitializationIssue(
                canonical: canonical,
                status: .unknown(withRaw(canonical, initialization.ecuRawResponse)),
                source: "AdapterInitializationReport.ecuCommunication"
            )
        case .malformed:
            let canonical = "Некорректный ответ ECU"
            appendInitializationIssue(
                canonical: canonical,
                status: .unknown(withRaw(canonical, initialization.ecuRawResponse)),
                source: "AdapterInitializationReport.ecuCommunication"
            )
        case .failed(let failure):
            appendInitializationIssue(
                canonical: failure.description,
                status: .readFailed(withRaw(failure.description, initialization.ecuRawResponse)),
                source: "AdapterInitializationReport.ecuCommunication"
            )
        }

        for command in initialization.commands {
            if case .failed(let failure) = command.outcome {
                let status: DiagnosticReportStatus = isReadFailed(initialization.status)
                    ? .readFailed(failure.description)
                    : .unknown(failure.description)
                appendInitializationIssue(
                    canonical: failure.description,
                    status: status,
                    source: "AdapterInitializationReport.commands[\(command.sequence)]"
                )
            }
        }

        if let failure = pidDiscovery.failure {
            switch pidDiscovery.state {
            case .partiallyDiscovered:
                appendIssue(&issues, stage: .pidDiscovery, status: .unknown(failure.description), source: "PIDSupportReport.failure")
            case .failed:
                appendIssue(&issues, stage: .pidDiscovery, status: .readFailed(failure.description), source: "PIDSupportReport.failure")
            case .notDiscovered, .discovering, .completed:
                break
            }
        }

        for range in pidDiscovery.unconfirmedRanges {
            appendIssue(
                &issues,
                stage: .pidDiscovery,
                status: .unknown("Диапазон \(range) не подтверждён."),
                source: "PIDSupportReport.unconfirmedRanges"
            )
        }

        for range in pidDiscovery.processedRanges {
            if case .failed(let failure) = range.status {
                appendIssue(
                    &issues,
                    stage: .pidDiscovery,
                    status: .unknown(failure.description),
                    source: "PIDSupportReport.processedRanges[\(range.command)]"
                )
            }
        }

        for parameter in liveData.parameters {
            appendIssue(
                &issues,
                stage: .liveData,
                status: parameter.status,
                source: "LiveDataSnapshot.parameters[\(parameter.id.rawValue)]"
            )
        }
        if case .unknown(let reason) = liveData.status, let reason {
            appendIssue(&issues, stage: .liveData, status: .unknown(reason), source: "LiveDataResult.aggregate")
        }

        for category in dtc.categories {
            appendIssue(
                &issues,
                stage: stage(for: category.category),
                status: category.status,
                source: "DTCResult.states[\(category.category.rawValue)]"
            )
        }

        appendIssue(&issues, stage: .freezeFrame, status: freezeFrame.status, source: "FreezeFrameResult.state")
        for parameter in freezeFrame.parameters {
            appendIssue(
                &issues,
                stage: .freezeFrame,
                status: parameter.status,
                source: "FreezeFrameSnapshot.parameters[\(parameter.id.rawValue)]"
            )
        }

        var seen = Set<String>()
        return issues.filter { seen.insert($0.id).inserted }
    }

    private func makeLogs(from inputs: DiagnosticReportInputs) -> [DiagnosticReportLogEntry] {
        var logs: [DiagnosticReportLogEntry] = []
        if let log = inputs.initializationLog {
            logs.append(DiagnosticReportLogEntry(stage: .initialization, text: log.text))
        }
        if let log = inputs.pidLog {
            logs.append(DiagnosticReportLogEntry(stage: .pidDiscovery, text: log.text))
        }
        if let log = inputs.liveData?.log {
            logs.append(DiagnosticReportLogEntry(stage: .liveData, text: log.text))
        }
        if let result = inputs.dtc {
            if let logsByCategory = result.logs {
                for category in DTCCategory.allCases {
                    if let log = logsByCategory[category] {
                        logs.append(DiagnosticReportLogEntry(stage: stage(for: category), text: log.text))
                    }
                }
            } else {
                logs.append(DiagnosticReportLogEntry(stage: .dtc, text: result.log.text))
            }
        }
        if let log = inputs.freezeFrame?.log {
            logs.append(DiagnosticReportLogEntry(stage: .freezeFrame, text: log.text))
        }
        return logs
    }

    private func stage(for category: DTCCategory) -> DiagnosticReportStage {
        switch category {
        case .stored: return .storedDTC
        case .pending: return .pendingDTC
        case .permanent: return .permanentDTC
        }
    }

    private func parameterID(_ id: OBDParameterID) -> DiagnosticParameterID {
        switch id {
        case .engineRPM: return .engineRPM
        case .coolantTemperature: return .coolantTemperature
        case .vehicleSpeed: return .vehicleSpeed
        }
    }

    private func withRaw(_ message: String, _ rawResponse: String?) -> String {
        guard let rawResponse, !rawResponse.isEmpty else { return message }
        return "\(DiagnosticLogSanitizer.text(message)); raw: \(DiagnosticLogSanitizer.rawPayload(rawResponse))"
    }

    private func appendIssue(
        _ issues: inout [DiagnosticReportIssue],
        stage: DiagnosticReportStage,
        status: DiagnosticReportStatus,
        source: String
    ) {
        guard let severity = severity(for: status), let message = status.reason else { return }
        issues.append(DiagnosticReportIssue(stage: stage, severity: severity, source: source, message: message))
    }

    private func severity(for status: DiagnosticReportStatus) -> DiagnosticReportIssueSeverity? {
        switch status {
        case .readFailed: return .error
        case .unavailable: return .warning
        case .unknown(let reason) where reason != nil: return .warning
        case .success, .noErrors, .unknown, .notAttempted, .inProgress: return nil
        }
    }

    private func isReadFailed(_ status: DiagnosticReportStatus) -> Bool {
        if case .readFailed = status { return true }
        return false
    }

    private func isUnavailable(_ status: DiagnosticReportStatus) -> Bool {
        if case .unavailable = status { return true }
        return false
    }

    private func isInProgress(_ status: DiagnosticReportStatus) -> Bool {
        if case .inProgress = status { return true }
        return false
    }

    private func isReading(_ state: FreezeFrameReadState) -> Bool {
        if case .reading = state { return true }
        return false
    }

    private func isUnknown(_ status: DiagnosticReportStatus) -> Bool {
        if case .unknown = status { return true }
        return false
    }
}
