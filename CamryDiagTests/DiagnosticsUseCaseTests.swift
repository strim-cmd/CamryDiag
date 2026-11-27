import XCTest
@testable import CamryDiag

final class DiagnosticsUseCaseTests: XCTestCase {
    func testConnectInitializesAdapterAndReturnsTypedReport() async throws {
        let session = FakeDiagnosticSession()
        session.setInitializeResult(.success(ELMInitializationFixtures.successfulReport()))

        let result = try await DiagnosticsUseCase(session: session).connect(
            host: "adapter.invalid",
            port: 35000
        )

        XCTAssertEqual(result.report.state, .initialized)
        XCTAssertEqual(result.report.adapterIdentification, ELMInitializationFixtures.adapterIdentification)
        XCTAssertEqual(result.report.protocolBefore, ELMInitializationFixtures.protocolDescription)
        XCTAssertEqual(result.report.protocolAfter, ELMInitializationFixtures.protocolDescription)
        XCTAssertEqual(result.report.ecuCommunication, .responded)
        XCTAssertEqual(result.report.ecuRawResponse, "4100BE3EA813>")
        XCTAssertEqual(result.report.commands.count, ELMInitializationFixtures.responseSequence().count)
        XCTAssertEqual(result.report.commands.first?.sequence, 1)
        XCTAssertEqual(result.report.commands.first?.command, "ATZ")
        XCTAssertEqual(result.report.commands.first?.outcome, .succeeded)
        XCTAssertTrue(result.log.text.contains("0100: 4100BE3EA813>"))
        XCTAssertEqual(session.connectCalls.count, 1)
        XCTAssertEqual(session.connectCalls.first?.host, "adapter.invalid")
        XCTAssertEqual(session.connectCalls.first?.port, 35000)
    }

    func testConnectSeparatesInitializationAndPIDLogs() async throws {
        let session = FakeDiagnosticSession()
        session.setInitializeResult(.success(ELMInitializationFixtures.successfulReport()))

        let result = try await DiagnosticsUseCase(session: session).connect(
            host: "adapter.invalid",
            port: 35000
        )

        XCTAssertNotEqual(result.initializationLog, result.pidSupportLog)
        XCTAssertTrue(result.initializationLog.text.contains("ATZ"))
        XCTAssertTrue(result.pidSupportLog.text.contains("0100"))
        XCTAssertEqual(result.log.text, "\(result.initializationLog.text)\n\(result.pidSupportLog.text)")
    }

    func testRefreshLiveDataUsesOnlyConfiguredOBDCommands() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("410C1AF8>", for: OBDCommand.rpm.rawValue)
        session.setResponse("410538>", for: OBDCommand.coolant.rawValue)
        session.setResponse("410D3C>", for: OBDCommand.speed.rawValue)

        let result = try await DiagnosticsUseCase(session: session).refreshLiveData()

        XCTAssertEqual(result.snapshot.rpm, 1726)
        XCTAssertEqual(result.snapshot.coolant, 16)
        XCTAssertEqual(result.snapshot.speed, 60)
        XCTAssertEqual(result.snapshot.parameters.count, 3)
        XCTAssertEqual(session.sentCommands, ["010C", "0105", "010D"])
    }

    func testUnsupportedPIDIsNilInsteadOfZero() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("410C>", for: OBDCommand.rpm.rawValue)
        session.setResponse("410538>", for: OBDCommand.coolant.rawValue)
        session.setResponse("410D3C>", for: OBDCommand.speed.rawValue)

        let result = try await DiagnosticsUseCase(session: session).refreshLiveData()

        XCTAssertNil(result.snapshot.rpm)
        XCTAssertEqual(result.snapshot.coolant, 16)
        XCTAssertEqual(result.snapshot.speed, 60)
    }

    func testReadCodesEmptyState() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("4300000000000000>", for: OBDCommand.readCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertEqual(result[.stored], .empty)
        XCTAssertEqual(session.sentCommands, ["03", "07", "0A"])
    }

    func testReadCodesDecodesCapturedResponse() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("4302013304200000>", for: OBDCommand.readCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        guard case .success(let codes) = result[.stored] else {
            return XCTFail("Expected .success, got \(result[.stored])")
        }
        XCTAssertEqual(codes.map(\.code), ["P0133", "P0420"])
        XCTAssertEqual(codes.map(\.category), [.stored, .stored])
        XCTAssertEqual(codes.map(\.service), [.stored, .stored])
    }

    func testReadCodesAddsCategoryLogsAndCompletionTimestamps() async throws {
        let session = FakeDiagnosticSession()
        session.setResponse("4300000000000000>", for: OBDCommand.readCodes.rawValue)
        session.setResponse("4700000000000000>", for: OBDCommand.readPendingCodes.rawValue)
        session.setResponse("4A00000000000000>", for: OBDCommand.readPermanentCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertNotNil(result.logs)
        XCTAssertEqual(result.logs?.keys.count, 3)
        XCTAssertTrue(result.logs?[.stored]?.text.contains("03:") ?? false)
        XCTAssertTrue(result.logs?[.pending]?.text.contains("07:") ?? false)
        XCTAssertTrue(result.logs?[.permanent]?.text.contains("0A:") ?? false)
        XCTAssertNotNil(result.readAtByCategory)
    }

    func testAdapterErrorIsMappedToDomainFailure() async throws {
        let session = FakeDiagnosticSession()
        session.setError(ELMError.adapterError("CAN ERROR"), for: OBDCommand.readCodes.rawValue)
        session.setError(ELMError.noData, for: OBDCommand.readPendingCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertEqual(result[.stored], .failed(.adapter("CAN ERROR")))
        XCTAssertEqual(result[.pending], .unavailable("NO DATA"))
    }

    func testStalePIDDiscoveryAfterDisconnectAndReconnectIsRejected() async throws {
        let session = FakeDiagnosticSession()
        session.setInitializeResult(.success(ELMInitializationFixtures.successfulReport()))
        let probeResponse = "\(ELMInitializationFixtures.probeResponse)>"
        session.setResponse(probeResponse, for: OBDCommand.supportedPIDs.rawValue)
        for range in OBDPIDRange.allCases.dropFirst() {
            let pid = String(range.commandString.dropFirst(2))
            session.setResponse("41\(pid)00000000>", for: range.commandString)
        }
        session.suspendNextSend(for: OBDCommand.supportedPIDs.rawValue)

        let useCase = DiagnosticsUseCase(session: session)
        let staleTask = Task { await useCase.discoverSupportedPIDs() }
        await waitForCondition { session.isSendSuspended }

        await useCase.disconnect()
        _ = try await useCase.connect(host: "adapter.invalid", port: 35000)

        session.completeSuspendedSend(.success(probeResponse))
        let stale = await staleTask.value

        let cache = useCase.pidSupportCache.report()
        XCTAssertEqual(stale.report, .notDiscovered)
        XCTAssertTrue(stale.log.text.contains("сессия изменена"))
        XCTAssertEqual(cache.state, .completed)
        XCTAssertTrue(cache.supportedPIDs.contains(0x0C))
    }

    private func waitForCondition(_ condition: @escaping () -> Bool) async {
        for _ in 0..<200 {
            if condition() { return }
            await Task.yield()
        }
        XCTFail("Condition was not satisfied")
    }
}
