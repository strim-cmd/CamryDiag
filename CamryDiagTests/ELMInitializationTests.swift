import XCTest
@testable import CamryDiag

final class ELMInitializationTests: XCTestCase {
    func testFullSequenceUsesReadOnlyInitCommandsAndRecordsTranscript() async throws {
        let (report, transport) = try await driveInitialization(
            ELMInitializationFixtures.responseSequence()
        )

        XCTAssertEqual(
            transport.sentCommands(),
            ["ATZ", "ATE0", "ATL0", "ATS0", "ATH0", "ATSP0", "ATI", "ATDP", "0100", "ATDP"]
        )
        XCTAssertEqual(report.outcome, .initialized)
        XCTAssertEqual(report.transcript.count, 10)
        XCTAssertEqual(report.rawObdResponse, "4100BE3EA813>")
        XCTAssertEqual(
            report.transcript.first { $0.command == "ATSP0" }?.rawResponses,
            ["SEARCHING...>", "OK>"]
        )
    }

    func testAdapterIdentificationIsReportedByAdapter() async throws {
        let (report, _) = try await driveInitialization(ELMInitializationFixtures.responseSequence())

        XCTAssertEqual(report.adapterIdentification, ELMInitializationFixtures.adapterIdentification)
        XCTAssertNotNil(report.steps.first { $0.command == "ATI" })
    }

    func testProtocolBeforeFirstOBDRequestIsRecorded() async throws {
        let (report, _) = try await driveInitialization(ELMInitializationFixtures.responseSequence())

        XCTAssertEqual(report.protocolBefore, ELMInitializationFixtures.protocolDescription)
    }

    func testProtocolAfterFirstOBDRequestIsRecorded() async throws {
        let (report, _) = try await driveInitialization(ELMInitializationFixtures.responseSequence())

        XCTAssertEqual(report.protocolAfter, ELMInitializationFixtures.protocolDescription)
        XCTAssertEqual(
            report.transcript.last?.command,
            "ATDP"
        )
    }

    func testSuccessfulECUProbeDoesNotDiscoverPIDs() async throws {
        let (report, _) = try await driveInitialization(ELMInitializationFixtures.responseSequence())

        XCTAssertEqual(
            report.ecuCommunication,
            .responded(rawResponse: "4100BE3EA813>")
        )
        XCTAssertEqual(
            report.steps.first { $0.command == OBDCommand.supportedPIDs.rawValue }?.result,
            .succeeded
        )
    }

    func testNoDataIsNotTreatedAsSuccessfulECUResponse() async throws {
        var steps = atCommandSteps()
        steps.append((OBDCommand.supportedPIDs.rawValue, ["NO DATA"]))
        steps.append(("ATDP", [ELMInitializationFixtures.protocolDescription]))

        let (report, transport) = try await driveInitialization(steps)

        guard case .ecuCommunicationUnavailable(let failure) = report.outcome else {
            return XCTFail("Expected ECU communication unavailable, got \(report.outcome)")
        }
        XCTAssertEqual(failure, .noData)
        XCTAssertEqual(report.rawObdResponse, "NO DATA>")
        XCTAssertEqual(transport.sentCommands().last, "ATDP")
    }

    func testNegativeProbeResponseIsRecorded() async throws {
        var steps = atCommandSteps()
        steps.append((OBDCommand.supportedPIDs.rawValue, ["7F0111"]))
        steps.append(("ATDP", [ELMInitializationFixtures.protocolDescription]))

        let (report, _) = try await driveInitialization(steps)

        guard case .ecuCommunicationUnavailable(let failure) = report.outcome else {
            return XCTFail("Expected ECU communication unavailable, got \(report.outcome)")
        }
        XCTAssertEqual(failure, .negativeResponse("7F0111>"))
        XCTAssertEqual(report.rawObdResponse, "7F0111>")
    }

    func testMalformedProbeResponseIsRecorded() async throws {
        var steps = atCommandSteps()
        steps.append((OBDCommand.supportedPIDs.rawValue, ["410012"]))
        steps.append(("ATDP", [ELMInitializationFixtures.protocolDescription]))

        let (report, _) = try await driveInitialization(steps)

        guard case .ecuCommunicationUnavailable(let failure) = report.outcome else {
            return XCTFail("Expected ECU communication unavailable, got \(report.outcome)")
        }
        XCTAssertEqual(failure, .malformedResponse("Некорректный ответ 0100"))
        XCTAssertEqual(report.rawObdResponse, "410012>")
    }

    func testQuestionMarkStopsInitializationAndKeepsTranscript() async throws {
        let steps: [ELMInitializationScriptStep] = [
            ("ATZ", ["ELM327 v1.5"]),
            ("ATE0", ["?"])
        ]

        let (report, transport) = try await driveInitialization(steps)

        guard case .adapterError(let failure) = report.outcome else {
            return XCTFail("Expected adapter error, got \(report.outcome)")
        }
        XCTAssertEqual(failure, .adapterRejected("?"))
        XCTAssertEqual(transport.sentCommands(), ["ATZ", "ATE0"])
        XCTAssertEqual(report.transcript.last?.rawResponses, ["?>"])
    }

    func testUnableToConnectStopsInitialization() async throws {
        let steps = atCommandSteps(replacing: "ATSP0", with: "UNABLE TO CONNECT")

        let (report, transport) = try await driveInitialization(steps)

        guard case .adapterError(let failure) = report.outcome else {
            return XCTFail("Expected adapter error, got \(report.outcome)")
        }
        XCTAssertEqual(failure, .unableToConnect("UNABLE TO CONNECT"))
        XCTAssertFalse(transport.sentCommands().contains("ATI"))
    }

    func testCANErrorStopsInitialization() async throws {
        let steps = atCommandSteps(replacing: "ATSP0", with: "CAN ERROR")

        let (report, _) = try await driveInitialization(steps)

        guard case .adapterError(let failure) = report.outcome else {
            return XCTFail("Expected adapter error, got \(report.outcome)")
        }
        XCTAssertEqual(failure, .canError("CAN ERROR"))
    }

    func testBusInitErrorStopsInitialization() async throws {
        let steps = atCommandSteps(replacing: "ATDP", with: "BUS INIT: ...ERROR")

        let (report, transport) = try await driveInitialization(steps)

        guard case .adapterError(let failure) = report.outcome else {
            return XCTFail("Expected adapter error, got \(report.outcome)")
        }
        XCTAssertEqual(failure, .busInitError("BUS INIT: ...ERROR"))
        XCTAssertFalse(transport.sentCommands().contains(OBDCommand.supportedPIDs.rawValue))
    }

    func testCommandTimeoutStopsInitialization() async throws {
        let (client, transport) = try await connectedClient(commandTimeout: 0.05)
        let task = Task { await client.initialize() }

        try await waitUntil { transport.sentCommands().count == 1 }
        transport.completeNextSend()
        transport.emitReceive(.data(Data("ELM327 v1.5>".utf8)))
        try await waitUntil { transport.sentCommands().count == 2 }
        transport.completeNextSend()

        let report = await task.value

        guard case .adapterError(let failure) = report.outcome else {
            return XCTFail("Expected adapter error, got \(report.outcome)")
        }
        guard case .commandTimeout = failure else {
            return XCTFail("Expected commandTimeout, got \(failure)")
        }
    }

    func testCancellationStopsInitialization() async throws {
        let (client, transport) = try await connectedClient()
        let task = Task { await client.initialize() }

        try await waitUntil { transport.sentCommands().count == 1 }
        task.cancel()
        let report = await task.value

        guard case .adapterError(let failure) = report.outcome else {
            return XCTFail("Expected adapter error, got \(report.outcome)")
        }
        XCTAssertEqual(failure, .cancellation)
    }

    func testStepErrorPreservesRawFrames() async throws {
        let steps: [ELMInitializationScriptStep] = [
            ("ATZ", ["ELM327 v1.5"]),
            ("ATE0", ["?"])
        ]

        let (report, _) = try await driveInitialization(steps)

        XCTAssertEqual(report.steps.count, 2)
        XCTAssertEqual(report.steps[0].rawResponses, ["ELM327 v1.5>"])
        XCTAssertEqual(report.steps[1].rawResponses, ["?>"])
        guard case .failed(let failure) = report.steps[1].result else {
            return XCTFail("Expected failed step, got \(report.steps[1].result)")
        }
        XCTAssertEqual(failure, .adapterRejected("?"))
    }

    func testCommandOrderIncludesSingleECUProbe() async throws {
        let (_, transport) = try await driveInitialization(ELMInitializationFixtures.responseSequence())
        let commands = transport.sentCommands()

        XCTAssertEqual(commands.filter { $0 == OBDCommand.supportedPIDs.rawValue }.count, 1)
        XCTAssertEqual(commands[commands.count - 2], OBDCommand.supportedPIDs.rawValue)
        XCTAssertEqual(commands.last, "ATDP")
    }

    func testWriteAndResetCommandsRemainForbidden() async throws {
        let (client, _) = try await connectedClient()
        let forbidden = ["04", "08", "2F", "2F0100", "10", "11", "3E", "ATWS", "ATZRA"]

        for command in forbidden {
            do {
                _ = try await client.send(command)
                XCTFail("Expected \(command) to be rejected")
            } catch let error as ELMError {
                guard case .invalidCommand = error else {
                    XCTFail("Expected invalidCommand for \(command), got \(error)")
                    continue
                }
            } catch {
                XCTFail("Expected ELMError.invalidCommand for \(command), got \(error)")
            }
        }
    }

    func testAdapterControlledFieldsAreSanitizedBeforeReportMapping() async throws {
        var steps = ELMInitializationFixtures.responseSequence()
        steps[6] = ("ATI", ["ELM327 Bearer abc%20def password: hunter2"])
        steps[7] = ("ATDP", ["ISO 15765-4 Authorization: Basic abc123 ssid: OfficeWiFi"])

        let (report, _) = try await driveInitialization(steps)

        XCTAssertTrue(report.adapterIdentification?.contains("ELM327") == true)
        XCTAssertFalse(report.adapterIdentification?.contains("abc%20def") == true)
        XCTAssertFalse(report.adapterIdentification?.contains("hunter2") == true)
        XCTAssertTrue(report.protocolBefore?.contains("ISO 15765-4") == true)
        XCTAssertFalse(report.protocolBefore?.contains("abc123") == true)
        XCTAssertFalse(report.protocolBefore?.contains("OfficeWiFi") == true)
        XCTAssertTrue(report.transcript.first { $0.command == "ATI" }?.rawResponses.first?.contains("hunter2") == true)
    }

    private func connectedClient(
        commandTimeout: TimeInterval = 1
    ) async throws -> (ELM327Client, FakeELMTransport) {
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport, commandTimeout: commandTimeout)
        try await client.connect(host: "127.0.0.1", port: 35000)
        return (client, transport)
    }

    private func driveInitialization(
        _ steps: [ELMInitializationScriptStep]
    ) async throws -> (ELMInitializationReport, FakeELMTransport) {
        let (client, transport) = try await connectedClient()
        let task = Task { await client.initialize() }

        for (index, step) in steps.enumerated() {
            try await waitUntil { transport.sentCommands().count >= index + 1 }
            transport.completeNextSend()
            for response in step.responses {
                transport.emitReceive(.data(Data(wire(response).utf8)))
            }
        }

        let report = await task.value
        return (report, transport)
    }

    private func atCommandSteps(
        replacing commandToReplace: String? = nil,
        with response: String? = nil
    ) -> [ELMInitializationScriptStep] {
        let allCommands = ["ATZ", "ATE0", "ATL0", "ATS0", "ATH0", "ATSP0", "ATI", "ATDP"]
        let commands: [String]
        if let commandToReplace, let index = allCommands.firstIndex(of: commandToReplace) {
            commands = Array(allCommands.prefix(through: index))
        } else {
            commands = allCommands
        }
        return commands.map { command in
            if command == commandToReplace {
                return (command, [response ?? "OK"])
            }
            if command == "ATZ" || command == "ATI" {
                return (command, [ELMInitializationFixtures.adapterIdentification])
            }
            return (command, ["OK"])
        }
    }

    private func wire(_ response: String) -> String {
        response.hasSuffix(">") ? response : response + ">"
    }

    private func waitUntil(
        timeout: TimeInterval = 2,
        condition: () async -> Bool
    ) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await condition() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Condition was not met before timeout")
    }
}
