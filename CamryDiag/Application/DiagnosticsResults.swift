import Foundation

struct DiagnosticLog: Equatable, Sendable {
    let text: String
}

struct AdapterInitializationResult: Equatable, Sendable {
    let report: AdapterInitializationReport
    let pidSupport: PIDSupportReport
    let log: DiagnosticLog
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

    init(
        states: [DTCCategory: DTCReadState],
        readAt: Date = Date(),
        log: DiagnosticLog
    ) {
        var resolved: [DTCCategory: DTCReadState] = [:]
        for category in DTCCategory.allCases {
            resolved[category] = states[category] ?? .notRead
        }
        self.states = resolved
        self.readAt = readAt
        self.log = log
    }

    subscript(category: DTCCategory) -> DTCReadState {
        states[category] ?? .notRead
    }
}
