import Foundation

enum DiagnosticParameterID: String, CaseIterable, Identifiable, Sendable {
    case engineRPM
    case coolantTemperature
    case vehicleSpeed

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .engineRPM: return "Обороты"
        case .coolantTemperature: return "ОЖ"
        case .vehicleSpeed: return "Скорость"
        }
    }
}

enum DiagnosticReportStage: String, CaseIterable, Sendable {
    case session
    case initialization
    case pidDiscovery
    case liveData
    case dtc
    case storedDTC
    case pendingDTC
    case permanentDTC
    case freezeFrame

    var displayName: String {
        switch self {
        case .session: return "Сессия"
        case .initialization: return "Инициализация ELM327"
        case .pidDiscovery: return "Поиск PID"
        case .liveData: return "Live Data"
        case .dtc: return "DTC"
        case .storedDTC: return "Stored DTC"
        case .pendingDTC: return "Pending DTC"
        case .permanentDTC: return "Permanent DTC"
        case .freezeFrame: return "Freeze Frame"
        }
    }
}

enum DiagnosticReportStatus: Equatable, Sendable {
    case success
    case noErrors
    case unavailable(String)
    case readFailed(String)
    case unknown(String?)
    case notAttempted
    case inProgress

    var label: String {
        switch self {
        case .success: return "Успешно"
        case .noErrors: return "Ошибок нет"
        case .unavailable(let reason): return "Недоступно: \(reason)"
        case .readFailed(let reason): return "Ошибка чтения: \(reason)"
        case .unknown(let reason): return reason.map { "Неизвестно: \($0)" } ?? "Неизвестно"
        case .notAttempted: return "Не выполнялось"
        case .inProgress: return "Выполняется"
        }
    }

    var reason: String? {
        switch self {
        case .unavailable(let reason), .readFailed(let reason): return reason
        case .unknown(let reason): return reason
        case .success, .noErrors, .notAttempted, .inProgress: return nil
        }
    }
}

enum DiagnosticReportIssueSeverity: String, Sendable {
    case error
    case warning

    var displayName: String {
        switch self {
        case .error: return "Ошибка"
        case .warning: return "Предупреждение"
        }
    }
}

struct DiagnosticReportIssue: Equatable, Sendable, Identifiable {
    let id: String
    let stage: DiagnosticReportStage
    let severity: DiagnosticReportIssueSeverity
    let source: String
    let message: String

    init(stage: DiagnosticReportStage, severity: DiagnosticReportIssueSeverity, source: String, message: String) {
        self.id = "\(stage.rawValue)|\(severity.rawValue)|\(source)|\(message)"
        self.stage = stage
        self.severity = severity
        self.source = source
        self.message = message
    }
}

struct DiagnosticReportLogEntry: Equatable, Sendable, Identifiable {
    let stage: DiagnosticReportStage
    let text: String

    var id: String { "\(stage.rawValue)|\(text)" }
}

struct DiagnosticReportConnectionState: Equatable, Sendable {
    let isConnected: Bool
    let status: String
}

struct DiagnosticSessionInformation: Equatable, Sendable {
    let startedAt: Date
    let generatedAt: Date
    let connection: DiagnosticReportConnectionState
    let adapterIdentification: String?
    let protocolBefore: String?
    let protocolAfter: String?
    let ecuIdentifier: String?
}

extension AdapterInitializationCommandOutcome {
    var reportStatus: DiagnosticReportStatus {
        switch self {
        case .succeeded: return .success
        case .failed(let failure): return .readFailed(failure.description)
        }
    }
}

struct DiagnosticReportELMInitialization: Equatable, Sendable {
    let state: AdapterInitializationState
    let status: DiagnosticReportStatus
    let adapterIdentification: String?
    let protocolBefore: String?
    let protocolAfter: String?
    let ecuCommunication: ECUCommunicationState
    let ecuRawResponse: String?
    let failure: AdapterInitializationFailure?
    let commands: [AdapterInitializationCommandResult]
    let transcript: [AdapterTranscriptEntry]
    let startedAt: Date?
    let finishedAt: Date?
}

struct DiagnosticReportPIDCache: Equatable, Sendable {
    let hasCachedReport: Bool
    let state: PIDSupportState?
    let supportedPIDCount: Int?
}

struct DiagnosticReportPIDDiscovery: Equatable, Sendable {
    let state: PIDSupportState
    let status: DiagnosticReportStatus
    let supportedPIDs: [UInt8]
    let processedRanges: [PIDRangeDiscovery]
    let unconfirmedRanges: [String]
    let failure: PIDSupportFailure?
    let discoveredAt: Date?
    let cache: DiagnosticReportPIDCache
}

struct DiagnosticReportLiveParameter: Equatable, Sendable, Identifiable {
    let id: DiagnosticParameterID
    let name: String
    let command: String
    let pid: UInt8
    let value: Double?
    let unit: String?
    let receivedAt: Date?
    let status: DiagnosticReportStatus
    let support: PIDSupportStatus?
    let read: PIDReadState?
}

struct DiagnosticReportLiveData: Equatable, Sendable {
    let status: DiagnosticReportStatus
    let parameters: [DiagnosticReportLiveParameter]
    let readAt: Date?
}

struct DiagnosticReportDTC: Equatable, Sendable, Identifiable {
    let category: DTCCategory
    let status: DiagnosticReportStatus
    let codes: [DiagnosticCode]
    let count: Int
    let readAt: Date?

    var id: String { category.rawValue }
}

struct DiagnosticReportDTCData: Equatable, Sendable {
    let status: DiagnosticReportStatus
    let readAt: Date?
    let categories: [DiagnosticReportDTC]
}

struct DiagnosticReportFreezeFrameParameter: Equatable, Sendable, Identifiable {
    let id: DiagnosticParameterID
    let name: String
    let pid: UInt8
    let frame: UInt8?
    let value: Double?
    let unit: String?
    let receivedAt: Date?
    let status: DiagnosticReportStatus
    let support: FreezeFrameSupportStatus?
    let read: FreezeFrameParameterReadState?
}

struct DiagnosticReportFreezeFrame: Equatable, Sendable {
    let support: FreezeFrameSupportStatus
    let status: DiagnosticReportStatus
    let supportedPIDs: [UInt8]
    let frame: UInt8?
    let dtc: DiagnosticCode?
    let source: DTCSource?
    let parameters: [DiagnosticReportFreezeFrameParameter]
    let receivedAt: Date?
    let readAt: Date?
    let error: String?
}

struct DiagnosticReport: Equatable, Sendable {
    let session: DiagnosticSessionInformation
    let initialization: DiagnosticReportELMInitialization
    let pidDiscovery: DiagnosticReportPIDDiscovery
    let liveData: DiagnosticReportLiveData
    let dtc: DiagnosticReportDTCData
    let freezeFrame: DiagnosticReportFreezeFrame
    let issues: [DiagnosticReportIssue]
    let logs: [DiagnosticReportLogEntry]
}
