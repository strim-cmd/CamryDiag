import Combine
import XCTest
@testable import CamryDiag

private final class CapturingDiagnosticLogger: DiagnosticEventLogging, @unchecked Sendable {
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

    func names() -> Set<String> {
        Set(events.map(\.name))
    }
}

private final class XCTestExpectationGate {
    private let lock = NSLock()
    private var fulfilled = false

    func fulfillOnce(_ expectation: XCTestExpectation) {
        lock.lock()
        guard !fulfilled else {
            lock.unlock()
            return
        }
        fulfilled = true
        lock.unlock()
        expectation.fulfill()
    }
}

private final class StallingDiagnosticLogWriter: DiagnosticLogWriting, @unchecked Sendable {
    private let release = DispatchSemaphore(value: 0)
    private let entered = DispatchSemaphore(value: 0)

    func writeLine(_ line: String, to url: URL) throws {
        try line.write(to: url, atomically: true, encoding: .utf8)
        entered.signal()
        release.wait()
    }

    func waitForWrite() {
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)
    }

    func resumeWrites() {
        release.signal()
    }
}

@MainActor
final class DiagnosticLoggingInstrumentationTests: XCTestCase {
    private func waitUntil(
        timeout: TimeInterval = 1.0,
        condition: () async -> Bool
    ) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await condition() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Timed out waiting for logging condition")
    }

    func testELMClientLogsConnectionLifecycleWithoutEndpoint() async throws {
        let transport = FakeELMTransport()
        let logger = CapturingDiagnosticLogger()
        let client = ELM327Client(transport: transport, logger: logger)

        try await client.connect(host: "127.0.0.1", port: 35000)
        try await waitUntil { logger.names().contains("connectionEstablished") }
        await client.disconnect()

        let names = logger.names()
        XCTAssertTrue(names.contains("connectionAttemptStarted"))
        XCTAssertTrue(names.contains("connectionEstablished"))
        XCTAssertTrue(names.contains("connectionClosed"))
        let serialized = logger.events.map { "\($0.name) \($0.message) \($0.metadata.values.joined(separator: " "))" }.joined()
        XCTAssertFalse(serialized.contains("127.0.0.1"))
        XCTAssertFalse(serialized.contains("35000"))
    }

    func testELMClientLogsRawCommandAndResponse() async throws {
        let transport = FakeELMTransport()
        let logger = CapturingDiagnosticLogger()
        let client = ELM327Client(transport: transport, logger: logger)
        try await client.connect(host: "127.0.0.1", port: 35000)

        let task = Task { try await client.send(OBDCommand.rpm.rawValue) }
        try await waitUntil {
            logger.names().contains("commandTransmitted") && transport.sentCommands().count == 1
        }
        transport.completeNextSend()
        try await Task.sleep(nanoseconds: 20_000_000)
        transport.emitReceive(.data(Data("410C1AF8>".utf8)))
        _ = try await task.value

        let transmitted = logger.events.first { $0.name == "commandTransmitted" }
        let received = logger.events.first { $0.name == "commandResponseReceived" }
        XCTAssertEqual(transmitted?.rawRequest, "010C")
        XCTAssertEqual(received?.rawResponse, "410C1AF8>")
        XCTAssertEqual(transmitted?.commandIdentifier, received?.commandIdentifier)
        await client.disconnect()
    }

    func testELMClientLogsInvalidCommandRejection() async throws {
        let logger = CapturingDiagnosticLogger()
        let client = ELM327Client(transport: FakeELMTransport(), logger: logger)
        do {
            _ = try await client.send("04")
            XCTFail("Expected invalid command")
        } catch {
        }
        XCTAssertTrue(logger.names().contains("commandRejected"))
        XCTAssertEqual(logger.events.first { $0.name == "commandRejected" }?.errorClass, .protocolError)
    }

    func testUseCaseLogsPIDDiscoveryLifecycleAndParserFailure() async throws {
        let session = FakeDiagnosticSession()
        let logger = CapturingDiagnosticLogger()
        let useCase = DiagnosticsUseCase(session: session, logger: logger)
        session.setResponse("410000000000>", for: OBDCommand.supportedPIDs.rawValue)
        _ = await useCase.discoverSupportedPIDs()

        XCTAssertTrue(logger.names().contains("pidDiscoveryStarted"))
        XCTAssertTrue(logger.names().contains("pidDiscoveryCompleted"))

        let failingSession = FakeDiagnosticSession()
        let failingLogger = CapturingDiagnosticLogger()
        failingSession.setResponse("ZZ", for: OBDCommand.supportedPIDs.rawValue)
        let failingUseCase = DiagnosticsUseCase(session: failingSession, logger: failingLogger)
        _ = await failingUseCase.discoverSupportedPIDs()
        let failure = failingLogger.events.first { $0.name == "pidBitmapParseFailed" }
        XCTAssertEqual(failure?.rawResponse, "ZZ")
        XCTAssertEqual(failure?.errorClass, .parser)
    }

    func testUseCaseLogsLiveDataDecodeAndReadFailure() async throws {
        let session = FakeDiagnosticSession()
        session.setError(
            ELMError.noData("Нет данных password: hunter2 endpoint 127.0.0.1:35000"),
            for: OBDCommand.rpm.rawValue
        )
        session.setResponse("410538>", for: OBDCommand.coolant.rawValue)
        session.setResponse("410D3C>", for: OBDCommand.speed.rawValue)
        let logger = CapturingDiagnosticLogger()
        let useCase = DiagnosticsUseCase(session: session, logger: logger)
        let correlation = DiagnosticCorrelation(
            sessionIdentifier: "live-failure-session",
            operationIdentifier: "live-failure-operation"
        )

        let result = try await useCase.refreshLiveData(correlation: correlation)

        XCTAssertNil(result.snapshot.rpm)
        XCTAssertEqual(result.snapshot.coolant, 16)
        XCTAssertEqual(result.snapshot.speed, 60)
        guard let rpmReading = result.snapshot.parameters[.engineRPM] else {
            return XCTFail("Missing RPM parameter reading")
        }
        guard case .readError(let reason) = rpmReading.read else {
            return XCTFail("RPM failure result was not reported as readError")
        }
        XCTAssertTrue(reason.contains("Нет данных"))
        XCTAssertFalse(reason.contains("hunter2"))
        XCTAssertFalse(reason.contains("127.0.0.1"))
        XCTAssertFalse(reason.contains("35000"))
        XCTAssertFalse(result.log.text.contains("hunter2"))
        XCTAssertFalse(result.log.text.contains("127.0.0.1"))

        let failures = logger.events.filter { $0.name == "liveParameterReadFailed" }
        XCTAssertEqual(failures.count, 1)
        let failure = failures.first
        XCTAssertNotNil(failure?.commandIdentifier)
        XCTAssertEqual(failure?.commandIdentifier, OBDCommand.rpm.rawValue)
        XCTAssertEqual(failure?.errorClass, .protocolError)
        XCTAssertEqual(failure?.sessionIdentifier, correlation.sessionIdentifier)
        XCTAssertEqual(failure?.operationIdentifier, correlation.operationIdentifier)
        XCTAssertTrue(logger.names().contains("liveDataRefreshCompleted"))
        let serializedEvents = logger.events.map {
            "\($0.name) \($0.message) \($0.metadata.values.joined(separator: " "))"
        }.joined()
        XCTAssertFalse(serializedEvents.contains("hunter2"))
        XCTAssertFalse(serializedEvents.contains("127.0.0.1"))
        XCTAssertFalse(serializedEvents.contains("35000"))
        let rpmDecoded = logger.events.filter {
            $0.name == "liveParameterDecoded" && $0.commandIdentifier == OBDCommand.rpm.rawValue
        }
        XCTAssertTrue(rpmDecoded.isEmpty)
        XCTAssertEqual(
            logger.events.filter {
                $0.name == "liveParameterDecoded" && $0.commandIdentifier == OBDCommand.coolant.rawValue
            }.count,
            1
        )
    }

    func testUseCaseLogsDTCDecodeAndFailure() async {
        let session = FakeDiagnosticSession()
        session.setResponse("4300000000000000>", for: OBDCommand.readCodes.rawValue)
        let logger = CapturingDiagnosticLogger()
        let useCase = DiagnosticsUseCase(session: session, logger: logger)

        _ = await useCase.readCodes()

        XCTAssertTrue(logger.names().contains("dtcReadStarted"))
        XCTAssertTrue(logger.names().contains("dtcServiceDecoded"))
        XCTAssertTrue(logger.names().contains("dtcServiceFailed"))
        XCTAssertTrue(logger.names().contains("dtcReadCompleted"))
    }

    func testUseCaseLogsFreezeFrameFailure() async {
        let session = FakeDiagnosticSession()
        let logger = CapturingDiagnosticLogger()
        let useCase = DiagnosticsUseCase(session: session, logger: logger)

        _ = await useCase.readFreezeFrame(frame: 0)

        XCTAssertTrue(logger.names().contains("freezeFrameReadStarted"))
        XCTAssertTrue(logger.names().contains("freezeFrameReadFailed"))
    }

    func testViewModelGeneratedCorrelationPropagatesThroughClientLogs() async throws {
        let probeResponse = "4100BE1FA812"
        let transport = ScriptedELMTransport(script: [
            ("ATZ", ["ELM327 v1.5"]),
            ("ATE0", ["OK"]),
            ("ATL0", ["OK"]),
            ("ATS0", ["OK"]),
            ("ATH0", ["OK"]),
            ("ATSP0", ["OK"]),
            ("ATI", ["ELM327 v1.5"]),
            ("ATDP", ["ISO 15765-4"]),
            (OBDCommand.supportedPIDs.rawValue, [probeResponse]),
            ("ATDP", ["ISO 15765-4"]),
            (OBDCommand.supportedPIDs.rawValue, [probeResponse]),
            (OBDCommand.rpm.rawValue, ["410C1AF8"]),
            (OBDCommand.coolant.rawValue, ["410538"]),
            (OBDCommand.speed.rawValue, ["410D3C"])
        ])
        let logger = CapturingDiagnosticLogger()
        let client = ELM327Client(transport: transport, logger: logger)
        let session = ELMDiagnosticSession(client: client)
        let useCase = DiagnosticsUseCase(session: session, logger: logger)
        let viewModel = DiagnosticsViewModel(useCase: useCase, logger: logger)

        await viewModel.toggleConnection(host: "127.0.0.1", port: "35000")
        try await waitUntil { viewModel.isConnected }
        await viewModel.refreshLiveData()
        try await waitUntil {
            logger.events.filter { $0.name == "liveParameterDecoded" }.count == 3
        }

        let connectStart = logger.events.first { $0.name == "diagnosticConnectStarted" }
        let liveStart = logger.events.first { $0.name == "liveDataRefreshStarted" }
        XCTAssertNotNil(connectStart?.sessionIdentifier)
        XCTAssertNotNil(connectStart?.operationIdentifier)
        XCTAssertNotNil(liveStart?.sessionIdentifier)
        XCTAssertNotNil(liveStart?.operationIdentifier)
        XCTAssertTrue(liveStart?.sessionIdentifier?.hasPrefix("session-") == true)
        XCTAssertTrue(liveStart?.operationIdentifier?.hasPrefix("live-data-") == true)
        XCTAssertEqual(connectStart?.sessionIdentifier, liveStart?.sessionIdentifier)
        XCTAssertNotEqual(connectStart?.operationIdentifier, liveStart?.operationIdentifier)

        let connectSession = connectStart?.sessionIdentifier ?? ""
        let connectOperation = connectStart?.operationIdentifier ?? ""
        let initCommands: Set<String> = Set(logger.events.compactMap { event in
            guard event.name == "commandTransmitted",
                  event.sessionIdentifier == connectSession,
                  event.operationIdentifier == connectOperation else { return nil }
            return event.rawRequest
        })
        XCTAssertEqual(initCommands, Set([
            "ATZ", "ATE0", "ATL0", "ATS0", "ATH0", "ATSP0", "ATI", "ATDP",
            OBDCommand.supportedPIDs.rawValue
        ]))

        let liveSession = liveStart?.sessionIdentifier ?? ""
        let liveOperation = liveStart?.operationIdentifier ?? ""
        let liveCommands = ["010C", "0105", "010D"]
        let liveTransmissions = logger.events.filter { event in
            event.name == "commandTransmitted" &&
            event.sessionIdentifier == liveSession &&
            event.operationIdentifier == liveOperation &&
            liveCommands.contains(event.rawRequest ?? "")
        }
        XCTAssertEqual(Set(liveTransmissions.compactMap(\.rawRequest)), Set(liveCommands))
        XCTAssertEqual(Set(liveTransmissions.compactMap(\.commandIdentifier)), Set(liveCommands))
        XCTAssertTrue(liveTransmissions.allSatisfy { $0.commandIdentifier == $0.rawRequest })
        XCTAssertEqual(Set(transport.sentCommands()), Set([
            "ATZ", "ATE0", "ATL0", "ATS0", "ATH0", "ATSP0", "ATI", "ATDP",
            OBDCommand.supportedPIDs.rawValue, "010C", "0105", "010D"
        ]))

        let liveResponses = logger.events.filter { event in
            event.name == "commandResponseReceived" &&
            event.sessionIdentifier == liveSession &&
            event.operationIdentifier == liveOperation &&
            liveCommands.contains(event.commandIdentifier ?? "")
        }
        XCTAssertEqual(Set(liveResponses.compactMap(\.commandIdentifier)), Set(liveCommands))
        for command in liveCommands {
            let transmitted = liveTransmissions.first { $0.commandIdentifier == command }
            let received = liveResponses.first { $0.commandIdentifier == command }
            XCTAssertNotNil(transmitted)
            XCTAssertNotNil(received)
            XCTAssertEqual(transmitted?.sessionIdentifier, received?.sessionIdentifier)
            XCTAssertEqual(transmitted?.operationIdentifier, received?.operationIdentifier)
            XCTAssertEqual(transmitted?.commandIdentifier, received?.commandIdentifier)
        }

        let decodedCommands: [String] = logger.events.compactMap { event in
            guard event.name == "liveParameterDecoded" else { return nil }
            return event.commandIdentifier
        }
        XCTAssertEqual(decodedCommands, liveCommands)
        XCTAssertFalse(logger.events.contains { event in
            event.name == "commandTransmitted" &&
            event.sessionIdentifier == connectSession &&
            event.operationIdentifier == connectOperation &&
            liveCommands.contains(event.rawRequest ?? "")
        })
        await client.disconnect()
    }

    func testPersistedTransportFailureSanitizesEndpoint() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CamryDiagTransportLogTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = DiagnosticFileLogStore(directory: directory)
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport, logger: store)
        try await client.connect(host: "127.0.0.1", port: 35000)
        transport.emitTransportEvent(.failed(.sendFailed("не удалось подключиться к 127.0.0.1:35000")))

        for _ in 0..<300 {
            let events = try await store.readEvents()
            if events.contains(where: { $0.name == "transportFailure" }) { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        let events = try await store.readEvents()
        let serialized = events.map {
            "\($0.name) \($0.message) \($0.metadata.values.joined(separator: " "))"
        }.joined()
        XCTAssertTrue(serialized.contains("transportFailure"))
        XCTAssertFalse(serialized.contains("127.0.0.1"))
        XCTAssertFalse(serialized.contains("35000"))

        let file = directory.appendingPathComponent("diagnostic-events.jsonl")
        let rawJSONL = try String(contentsOf: file, encoding: .utf8)
        XCTAssertTrue(rawJSONL.contains("transportFailure"))
        XCTAssertFalse(rawJSONL.contains("127.0.0.1"))
        XCTAssertFalse(rawJSONL.contains("35000"))
        await client.disconnect()
    }

    func testELM327CommandsDoNotBlockOnStalledLogWriter() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CamryDiagCommandLogTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let writer = StallingDiagnosticLogWriter()
        let store = DiagnosticFileLogStore(directory: directory, writer: writer)
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport, logger: store)

        try await client.connect(host: "127.0.0.1", port: 35000)
        writer.waitForWrite()

        let task = Task { try await client.send(OBDCommand.rpm.rawValue) }
        try await waitUntil { transport.sentCommands().count == 1 }
        transport.completeNextSend()
        transport.emitReceive(.data(Data("410C1AF8>".utf8)))
        let response = try await task.value
        XCTAssertEqual(response, "410C1AF8>")

        _ = try await store.readEvents()
        await client.disconnect()
        writer.resumeWrites()
    }

    func testConnectInitializeAndDisconnectRemainIndependentOfStalledLogWriter() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CamryDiagLifecycleLogTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let script: [ScriptedELMTransport.ScriptStep] = [
            ("ATZ", ["ELM327 v1.5"]),
            ("ATE0", ["OK"]),
            ("ATL0", ["OK"]),
            ("ATS0", ["OK"]),
            ("ATH0", ["OK"]),
            ("ATSP0", ["OK"]),
            ("ATI", ["ELM327 v1.5"]),
            ("ATDP", ["ISO 15765-4"]),
            ("0100", ["4100BE1FA812"]),
            ("ATDP", ["ISO 15765-4"]),
            ("0100", ["4100BE1FA812"]),
            ("010C", ["410C1AF8"]),
            ("0105", ["410538"]),
            ("010D", ["410D3C"])
        ]
        let transport = ScriptedELMTransport(script: script)
        let writer = StallingDiagnosticLogWriter()
        let store = DiagnosticFileLogStore(directory: directory, writer: writer)
        let client = ELM327Client(transport: transport, logger: store)
        let session = ELMDiagnosticSession(client: client)
        let useCase = DiagnosticsUseCase(session: session, logger: store)

        try await client.connect(host: "127.0.0.1", port: 35000)
        writer.waitForWrite()
        _ = try await useCase.refreshLiveData()

        try await waitUntil {
            transport.sentCommands().contains(OBDCommand.speed.rawValue)
        }
        let eventsDuringStall = try await store.readEvents()
        XCTAssertTrue(eventsDuringStall.isEmpty)

        await client.disconnect()
        try await waitUntil { !client.isConnected }
        writer.resumeWrites()
    }

    func testViewModelLogsSessionGenerationOnInvalidPort() async {
        let logger = CapturingDiagnosticLogger()
        let viewModel = DiagnosticsViewModel(
            useCase: DiagnosticsUseCase(session: FakeDiagnosticSession()),
            logger: logger
        )

        await viewModel.toggleConnection(host: "adapter.invalid", port: "bad password: hunter2 127.0.0.1:35000")

        XCTAssertTrue(logger.names().contains("uiSessionStarted"))
        XCTAssertEqual(logger.events.first { $0.name == "uiSessionStarted" }?.metadata["to"], "1")
        XCTAssertFalse(viewModel.log.contains("hunter2"))
        XCTAssertFalse(viewModel.log.contains("127.0.0.1"))
        XCTAssertFalse(viewModel.log.contains("35000"))
    }

    func testPublishedConnectionStatusSanitizesTransportFailure() async throws {
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport)
        try await client.connect(host: "127.0.0.1", port: 35000)

        let statusExpectation = expectation(description: "sanitized failure status")
        let statusGate = XCTestExpectationGate()
        let subscribed = DispatchSemaphore(value: 0)
        let cancellable = client.connectionStatePublisher.sink { connected, status in
            if connected { subscribed.signal() }
            if !connected && status.contains("Ошибка") { statusGate.fulfillOnce(statusExpectation) }
        }
        XCTAssertEqual(subscribed.wait(timeout: .now() + 2), .success)

        transport.emitTransportEvent(
            .failed(.sendFailed("не удалось подключиться: password: hunter2 127.0.0.1:35000"))
        )
        await fulfillment(of: [statusExpectation], timeout: 2)

        withExtendedLifetime(cancellable) {
            XCTAssertTrue(client.status.contains("Ошибка"))
            XCTAssertFalse(client.status.contains("hunter2"))
            XCTAssertFalse(client.status.contains("127.0.0.1"))
            XCTAssertFalse(client.status.contains("35000"))
        }
        await client.disconnect()
    }
}
