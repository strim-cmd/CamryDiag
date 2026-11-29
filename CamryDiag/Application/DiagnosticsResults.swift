import Foundation

struct DiagnosticLog: Equatable, Sendable {
    let text: String

    init(text: String) {
        self.text = DiagnosticLogSanitizer.text(text)
    }
}

struct AdapterInitializationResult: Equatable, Sendable {
    let report: AdapterInitializationReport
    let pidSupport: PIDSupportReport
    let log: DiagnosticLog
    let initializationLog: DiagnosticLog
    let pidSupportLog: DiagnosticLog

    init(
        report: AdapterInitializationReport,
        pidSupport: PIDSupportReport,
        log: DiagnosticLog,
        initializationLog: DiagnosticLog? = nil,
        pidSupportLog: DiagnosticLog? = nil
    ) {
        self.report = report
        self.pidSupport = pidSupport
        self.log = log
        self.initializationLog = initializationLog ?? log
        self.pidSupportLog = pidSupportLog ?? log
    }
}

struct PIDSupportResult: Equatable, Sendable {
    let report: PIDSupportReport
    let log: DiagnosticLog
}

struct LiveDataResult: Equatable, Sendable {
    let snapshot: LiveDataSnapshot
    let log: DiagnosticLog
}

struct DTCResult: Equatable, Sendable {
    let states: [DTCCategory: DTCReadState]
    let readAt: Date
    let log: DiagnosticLog
    let logs: [DTCCategory: DiagnosticLog]?
    let readAtByCategory: [DTCCategory: Date]?

    init(
        states: [DTCCategory: DTCReadState],
        readAt: Date = Date(),
        log: DiagnosticLog,
        logs: [DTCCategory: DiagnosticLog]? = nil,
        readAtByCategory: [DTCCategory: Date]? = nil
    ) {
        var resolved: [DTCCategory: DTCReadState] = [:]
        for category in DTCCategory.allCases {
            resolved[category] = states[category] ?? .notRead
        }
        self.states = resolved
        self.readAt = readAt
        self.log = log
        self.logs = logs
        self.readAtByCategory = readAtByCategory
    }

    subscript(category: DTCCategory) -> DTCReadState {
        states[category] ?? .notRead
    }
}
