import Foundation

protocol DiagnosticEventLogging: Sendable {
    func record(_ event: DiagnosticLogEvent)
}

struct NoOpDiagnosticEventLogger: DiagnosticEventLogging {
    func record(_ event: DiagnosticLogEvent) {}
}
