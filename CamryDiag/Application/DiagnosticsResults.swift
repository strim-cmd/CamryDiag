import Foundation

struct DiagnosticLog: Equatable, Sendable {
    let text: String
}

struct LiveDataResult: Equatable, Sendable {
    let snapshot: LiveDataSnapshot
    let log: DiagnosticLog
}

struct DTCResult: Equatable, Sendable {
    let state: DTCReadState
    let log: DiagnosticLog
}
