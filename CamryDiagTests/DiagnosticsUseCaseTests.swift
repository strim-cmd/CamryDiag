import XCTest
@testable import CamryDiag

private final class CapturingUseCaseLogger: DiagnosticEventLogging, @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [DiagnosticLogEvent] = []

    func record(_ event: DiagnosticLogEvent) {
        lock.lock()
        recorded.append(event)
        lock.unlock()
    }

    var events: [DiagnosticLogEvent] {
        lock.lock()
        defer { lock.unlock() }
        return recorded
    }
}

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
        let logger = CapturingUseCaseLogger()

        let result = try await DiagnosticsUseCase(session: session, logger: logger).refreshLiveData()

        XCTAssertEqual(result.snapshot.rpm, 1726)
        XCTAssertEqual(result.snapshot.coolant, 16)
        XCTAssertEqual(result.snapshot.speed, 60)
        XCTAssertEqual(result.snapshot.parameters.count, 3)
        XCTAssertEqual(session.sentCommands, ["010C", "0105", "010D"])
        let decodedCommands = logger.events.filter { $0.name == "liveParameterDecoded" }.compactMap(\.commandIdentifier)
        XCTAssertEqual(decodedCommands, ["010C", "0105", "010D"])
        XCTAssertFalse(logger.events.contains { $0.name == "liveParameterReadFailed" })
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
        session.setError(ELMError.noData(), for: OBDCommand.readPendingCodes.rawValue)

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
        guard await waitForCondition({ session.isSendSuspended }) else { return }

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

    func testCorrelationIsPropagatedToSessionAndCommands() async throws {
        let session = FakeDiagnosticSession()
        session.setInitializeResult(.success(ELMInitializationFixtures.successfulReport()))
        let probeResponse = "\(ELMInitializationFixtures.probeResponse)>"
        session.setResponse(probeResponse, for: OBDCommand.supportedPIDs.rawValue)
        for range in OBDPIDRange.allCases.dropFirst() {
            let pid = String(range.commandString.dropFirst(2))
            session.setResponse("41\(pid)00000000>", for: range.commandString)
        }

        let expected = DiagnosticCorrelation(
            sessionIdentifier: "session-correlation-test",
            operationIdentifier: "connect-correlation-test"
        )
        _ = try await DiagnosticsUseCase(session: session).connect(
            host: "adapter.invalid",
            port: 35000,
            correlation: expected
        )

        XCTAssertEqual(session.connectCorrelations, [expected])
        XCTAssertEqual(session.initializeCorrelations, [expected])
        let commandCorrelations = session.commandCorrelations.compactMap { $0 }
        XCTAssertEqual(commandCorrelations.count, session.sentCommands.count)
        XCTAssertTrue(commandCorrelations.allSatisfy { $0.sessionIdentifier == expected.sessionIdentifier })
        XCTAssertTrue(commandCorrelations.allSatisfy { $0.operationIdentifier == expected.operationIdentifier })
        XCTAssertEqual(commandCorrelations.map(\.commandIdentifier), session.sentCommands)
    }

    func testInjectedLiveDataFailureIsReportedPerParameter() async throws {
        let session = FakeDiagnosticSession()
        session.setError(ELMError.connectionFailed("Сбой связи"), for: OBDCommand.rpm.rawValue)
        session.setResponse("410538>", for: OBDCommand.coolant.rawValue)
        session.setResponse("410D3C>", for: OBDCommand.speed.rawValue)

        let result = try await DiagnosticsUseCase(session: session).refreshLiveData()

        XCTAssertNil(result.snapshot.rpm)
        XCTAssertEqual(result.snapshot.coolant, 16)
        XCTAssertTrue(result.log.text.contains("ошибка чтения"))
    }

    @discardableResult
    private func waitForCondition(_ condition: @escaping () -> Bool) async -> Bool {
        for _ in 0..<200 {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Condition was not satisfied")
        return false
    }
}
