import Foundation
@testable import CamryDiag

typealias ELMInitializationScriptStep = (command: String, responses: [String])

enum ELMInitializationFixtures {
    static let adapterIdentification = "ELM327 v1.5"
    static let protocolDescription = "ISO 15765-4 (CAN 11/500)"
    static let probeResponse = "4100BE3EA813"

    static func responseSequence() -> [ELMInitializationScriptStep] {
        [
            ("ATZ", ["ELM327 v1.5"]),
            ("ATE0", ["OK"]),
            ("ATL0", ["OK"]),
            ("ATS0", ["OK"]),
            ("ATH0", ["OK"]),
            ("ATSP0", ["SEARCHING...", "OK"]),
            ("ATI", ["ELM327 v1.5"]),
            ("ATDP", [protocolDescription]),
            (OBDCommand.supportedPIDs.rawValue, [probeResponse]),
            ("ATDP", [protocolDescription])
        ]
    }

    static func successfulReport() -> ELMInitializationReport {
        let startedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let finishedAt = startedAt.addingTimeInterval(0.12)
        let transcript = responseSequence().map {
            ELMTranscriptEntry(command: $0.command, rawResponses: $0.responses.map { "\($0)>" })
        }
        let steps = responseSequence().map {
            ELMInitializationStep(
                command: $0.command,
                rawResponses: $0.responses.map { "\($0)>" },
                result: .succeeded
            )
        }

        return ELMInitializationReport(
            outcome: .initialized,
            adapterIdentification: adapterIdentification,
            protocolBefore: protocolDescription,
            protocolAfter: protocolDescription,
            ecuCommunication: .responded(rawResponse: "\(probeResponse)>"),
            steps: steps,
            rawObdResponse: "\(probeResponse)>",
            transcript: transcript,
            startedAt: startedAt,
            finishedAt: finishedAt
        )
    }
}
