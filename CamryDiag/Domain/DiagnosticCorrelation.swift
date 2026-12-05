import Foundation

struct DiagnosticCorrelation: Equatable, Sendable {
    let sessionIdentifier: String
    let operationIdentifier: String
    let commandIdentifier: String?

    init(
        sessionIdentifier: String,
        operationIdentifier: String,
        commandIdentifier: String? = nil
    ) {
        self.sessionIdentifier = sessionIdentifier
        self.operationIdentifier = operationIdentifier
        self.commandIdentifier = commandIdentifier
    }

    func withCommandIdentifier(_ identifier: String) -> DiagnosticCorrelation {
        DiagnosticCorrelation(
            sessionIdentifier: sessionIdentifier,
            operationIdentifier: operationIdentifier,
            commandIdentifier: identifier
        )
    }

    func derivingOperation(_ suffix: String) -> DiagnosticCorrelation {
        DiagnosticCorrelation(
            sessionIdentifier: sessionIdentifier,
            operationIdentifier: "\(operationIdentifier)-\(suffix)",
            commandIdentifier: nil
        )
    }
}
