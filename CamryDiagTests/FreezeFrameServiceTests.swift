import XCTest
@testable import CamryDiag

final class FreezeFrameServiceTests: XCTestCase {
    func testReadsSupportedFrameWithDTCAndThreeValues() async throws {
        let session = configuredSession(frame: 0x00)
        session.setResponse("420000BE3EA813>", for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0))
        session.setResponse("4202000133>", for: FreezeFrameCommand.make(pid: .triggeringDTC, frame: 0))
        session.setResponse("420C001160>", for: FreezeFrameCommand.make(pid: .rpm, frame: 0))
        session.setResponse("42050050>", for: FreezeFrameCommand.make(pid: .coolant, frame: 0))
        session.setResponse("420D003C>", for: FreezeFrameCommand.make(pid: .speed, frame: 0))

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        guard case .success(let snapshot) = result.state else {
            return XCTFail("Expected .success, got \(result.state)")
        }
        XCTAssertEqual(snapshot.frame, 0)
        XCTAssertEqual(snapshot.dtc?.code, "P0133")
        XCTAssertEqual(snapshot.parameters[.engineRPM]?.numericValue, 1112)
        XCTAssertEqual(snapshot.parameters[.coolantTemperature]?.numericValue, 40)
        XCTAssertEqual(snapshot.parameters[.vehicleSpeed]?.numericValue, 60)
        XCTAssertEqual(session.sentCommands, ["020000", "020200", "020C00", "020500", "020D00"])
    }

    func testFrameZeroAndOneAreSeparate() async throws {
        let session = configuredSession(frame: 0x01)
        session.setResponse("420001BE3EA813>", for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 1))
        session.setResponse("4202010133>", for: FreezeFrameCommand.make(pid: .triggeringDTC, frame: 1))
        session.setResponse("420C011160>", for: FreezeFrameCommand.make(pid: .rpm, frame: 1))
        session.setResponse("42050150>", for: FreezeFrameCommand.make(pid: .coolant, frame: 1))
        session.setResponse("420D013C>", for: FreezeFrameCommand.make(pid: .speed, frame: 1))

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 1)

        guard case .success(let snapshot) = result.state else {
            return XCTFail("Expected .success, got \(result.state)")
        }
        XCTAssertEqual(snapshot.frame, 1)
        XCTAssertEqual(snapshot.parameters[.engineRPM]?.frame, 1)
        XCTAssertEqual(session.sentCommands, ["020001", "020201", "020C01", "020501", "020D01"])
    }

    func testNoStoredFrameDoesNotBecomeEmptySnapshot() async throws {
        let session = configuredSession(frame: 0x00)
        session.setResponse("420000BE3EA813>", for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0))
        session.setResponse("4202000000>", for: FreezeFrameCommand.make(pid: .triggeringDTC, frame: 0))

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        XCTAssertEqual(result.state, .noFrame(0))
        XCTAssertEqual(session.sentCommands, ["020000", "020200"])
    }

    func testUnsupportedPIDIsNotRequested() async throws {
        let session = configuredSession(frame: 0x00)
        session.setResponse("42000000000000>", for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0))
        session.setResponse("4202000133>", for: FreezeFrameCommand.make(pid: .triggeringDTC, frame: 0))

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        guard case .success(let snapshot) = result.state else {
            return XCTFail("Expected .success, got \(result.state)")
        }
        XCTAssertEqual(snapshot.parameters[.engineRPM]?.support, .unsupported)
        XCTAssertEqual(snapshot.parameters[.engineRPM]?.read, .notRead)
        XCTAssertEqual(session.sentCommands, ["020000", "020200"])
    }

    func testOnePIDErrorDoesNotDestroyOthers() async throws {
        let session = configuredSession(frame: 0x00)
        session.setResponse("420000BE3EA813>", for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0))
        session.setResponse("4202000133>", for: FreezeFrameCommand.make(pid: .triggeringDTC, frame: 0))
        session.setError(ELMError.noData(), for: FreezeFrameCommand.make(pid: .rpm, frame: 0))
        session.setResponse("42050050>", for: FreezeFrameCommand.make(pid: .coolant, frame: 0))
        session.setResponse("420D003C>", for: FreezeFrameCommand.make(pid: .speed, frame: 0))

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        guard case .success(let snapshot) = result.state else {
            return XCTFail("Expected .success, got \(result.state)")
        }
        XCTAssertEqual(snapshot.parameters[.engineRPM]?.read, .unavailable("NO DATA"))
        XCTAssertEqual(snapshot.parameters[.coolantTemperature]?.numericValue, 40)
        XCTAssertEqual(snapshot.parameters[.vehicleSpeed]?.numericValue, 60)
    }

    func testNoDataForSupportProbeIsUnavailable() async throws {
        let session = FakeDiagnosticSession()
        session.setError(ELMError.noData(), for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0))

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        XCTAssertEqual(result.state, .unavailable("NO DATA"))
    }

    func testTimeoutIsFailedTransport() async throws {
        let session = FakeDiagnosticSession()
        session.setError(
            ELMError.timeout("таймаут"),
            for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0)
        )

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        XCTAssertEqual(result.state, .failed(.transport("таймаут")))
    }

    func testCancellationIsFailed() async throws {
        let session = FakeDiagnosticSession()
        session.setError(
            ELMError.cancelled,
            for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0)
        )

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        XCTAssertEqual(result.state, .failed(.cancelled))
    }

    func testLiveDataCommandsUntouched() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("410C1AF8>", for: OBDCommand.rpm.rawValue)
        session.setResponse("410538>", for: OBDCommand.coolant.rawValue)
        session.setResponse("410D3C>", for: OBDCommand.speed.rawValue)

        let result = try await DiagnosticsUseCase(session: session).refreshLiveData()

        XCTAssertEqual(session.sentCommands, ["010C", "0105", "010D"])
        XCTAssertEqual(result.snapshot.parameters.count, 3)
    }

    func testDTCCommandsUntouched() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("4300000000000000>", for: OBDCommand.readCodes.rawValue)

        _ = await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertEqual(session.sentCommands, ["03", "07", "0A"])
        XCTAssertFalse(session.sentCommands.contains { $0.hasPrefix("02") })
    }

    func testFIFOOrderPreserved() async throws {
        let session = configuredSession(frame: 0x00)
        session.setResponse("420000BE3EA813>", for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0))
        session.setResponse("4202000133>", for: FreezeFrameCommand.make(pid: .triggeringDTC, frame: 0))
        session.setResponse("420C001160>", for: FreezeFrameCommand.make(pid: .rpm, frame: 0))
        session.setResponse("42050050>", for: FreezeFrameCommand.make(pid: .coolant, frame: 0))
        session.setResponse("420D003C>", for: FreezeFrameCommand.make(pid: .speed, frame: 0))

        _ = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        XCTAssertEqual(
            session.sentCommands,
            ["020000", "020200", "020C00", "020500", "020D00"]
        )
    }

    func testMode02AllowListAcceptsExactCommands() async throws {
        let client = ELM327Client(transport: FakeELMTransport())
        for command in ["020000", "020200", "020C00", "020500", "020D01", "020DFF"] {
            await assertCommandPassesValidation(command, client: client)
        }
        await client.disconnect()
    }

    func testMode02AllowListRejectsArbitraryPayload() async throws {
        let client = ELM327Client(transport: FakeELMTransport())
        for command in ["02", "020E00", "020C0000", "020CGG", "020C0001"] {
            await assertInvalidCommand(command, client: client)
        }
        await client.disconnect()
    }

    func testForbiddenCommandsStillBlocked() async throws {
        let client = ELM327Client(transport: FakeELMTransport())
        for command in ["04", "08", "2F", "2F0100", "10", "11", "3E", "ATH1", "ATSH"] {
            await assertInvalidCommand(command, client: client)
        }
        await client.disconnect()
    }

    func testZeroValuesAreNotTreatedAsMissing() async throws {
        let session = configuredSession(frame: 0x00)
        session.setResponse("420000BE3EA813>", for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0))
        session.setResponse("4202000133>", for: FreezeFrameCommand.make(pid: .triggeringDTC, frame: 0))
        session.setResponse("420C000000>", for: FreezeFrameCommand.make(pid: .rpm, frame: 0))
        session.setResponse("42050000>", for: FreezeFrameCommand.make(pid: .coolant, frame: 0))
        session.setResponse("420D0000>", for: FreezeFrameCommand.make(pid: .speed, frame: 0))

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        guard case .success(let snapshot) = result.state else {
            return XCTFail("Expected .success, got \(result.state)")
        }
        XCTAssertEqual(snapshot.parameters[.engineRPM]?.numericValue, 0)
        XCTAssertEqual(snapshot.parameters[.coolantTemperature]?.numericValue, -40)
        XCTAssertEqual(snapshot.parameters[.vehicleSpeed]?.numericValue, 0)
    }

    func testDecoderDoesNotUseLiveDataResponse() async throws {
        let session = configuredSession(frame: 0x00)
        session.setResponse("420000BE3EA813>", for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0))
        session.setResponse("4202000133>", for: FreezeFrameCommand.make(pid: .triggeringDTC, frame: 0))
        session.setResponse("410C1AF8>", for: FreezeFrameCommand.make(pid: .rpm, frame: 0))
        session.setResponse("42050050>", for: FreezeFrameCommand.make(pid: .coolant, frame: 0))
        session.setResponse("420D003C>", for: FreezeFrameCommand.make(pid: .speed, frame: 0))

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        guard case .success(let snapshot) = result.state else {
            return XCTFail("Expected .success, got \(result.state)")
        }
        XCTAssertNil(snapshot.parameters[.engineRPM]?.numericValue)
        guard case .failed = snapshot.parameters[.engineRPM]?.read else {
            return XCTFail("Expected Mode 01 response to be rejected")
        }
    }

    func testMode02SupportUsesSeparateBitmapNotMode01() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse(
            "4100BE3EA813>",
            for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0)
        )

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        guard case .failed(let failure) = result.state else {
            return XCTFail("Expected .failed, got \(result.state)")
        }
        guard case .invalidResponse = failure else {
            return XCTFail("Expected invalidResponse, got \(failure)")
        }
    }

    func testUnsolicitedFramesDoNotContaminateResult() async throws {
        let session = configuredSession(frame: 0x00)
        session.setResponse("420000BE3EA813>", for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0))
        session.setResponse("4202000133>", for: FreezeFrameCommand.make(pid: .triggeringDTC, frame: 0))
        session.setResponse("420C001160>", for: FreezeFrameCommand.make(pid: .rpm, frame: 0))
        session.setUnsolicitedFrames(
            ["420C001170>"],
            for: FreezeFrameCommand.make(pid: .rpm, frame: 0)
        )
        session.setResponse("42050050>", for: FreezeFrameCommand.make(pid: .coolant, frame: 0))
        session.setResponse("420D003C>", for: FreezeFrameCommand.make(pid: .speed, frame: 0))

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        guard case .success(let snapshot) = result.state else {
            return XCTFail("Expected .success, got \(result.state)")
        }
        XCTAssertNil(snapshot.parameters[.engineRPM]?.numericValue)
        guard case .failed = snapshot.parameters[.engineRPM]?.read else {
            return XCTFail("Expected multiple responses to be rejected")
        }
    }

    func testSourceRemainsUnknownWithHeadersDisabled() async throws {
        let session = configuredSession(frame: 0x00)
        session.setResponse("420000BE3EA813>", for: FreezeFrameCommand.make(pid: .supportedPIDs, frame: 0))
        session.setResponse("4202000133>", for: FreezeFrameCommand.make(pid: .triggeringDTC, frame: 0))
        session.setResponse("420C001160>", for: FreezeFrameCommand.make(pid: .rpm, frame: 0))
        session.setResponse("42050050>", for: FreezeFrameCommand.make(pid: .coolant, frame: 0))
        session.setResponse("420D003C>", for: FreezeFrameCommand.make(pid: .speed, frame: 0))

        let result = await DiagnosticsUseCase(session: session).readFreezeFrame(frame: 0)

        guard case .success(let snapshot) = result.state else {
            return XCTFail("Expected .success, got \(result.state)")
        }
        XCTAssertEqual(snapshot.source, .unknown(headersDisabled: true))
        XCTAssertEqual(snapshot.dtc?.source, .unknown(headersDisabled: true))
    }

    private func configuredSession(frame: UInt8) -> FakeDiagnosticSession {
        FakeDiagnosticSession()
    }

    private func assertCommandPassesValidation(
        _ command: String,
        client: ELM327Client,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        do {
            _ = try await client.send(command)
            XCTFail("Expected \(command) to be accepted by validation", file: file, line: line)
        } catch let error as ELMError {
            switch error {
            case .notConnected:
                return
            default:
                XCTFail("Expected notConnected, got \(error)", file: file, line: line)
            }
        } catch {
            XCTFail("Unexpected error: \(error)", file: file, line: line)
        }
    }

    private func assertInvalidCommand(
        _ command: String,
        client: ELM327Client,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        do {
            _ = try await client.send(command)
            XCTFail("Expected \(command) to be rejected", file: file, line: line)
        } catch let error as ELMError {
            guard case .invalidCommand = error else {
                return XCTFail("Expected invalidCommand, got \(error)", file: file, line: line)
            }
        } catch {
            XCTFail("Unexpected error: \(error)", file: file, line: line)
        }
    }
}
