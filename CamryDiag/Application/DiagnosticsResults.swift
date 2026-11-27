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
    let state: DTCReadState
    let log: DiagnosticLog
}
