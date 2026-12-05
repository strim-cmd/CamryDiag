import XCTest
@testable import CamryDiag

final class ELM327ClientQueueTests: XCTestCase {
    private let validCommands = [
        OBDCommand.rpm.rawValue,
        OBDCommand.coolant.rawValue,
        OBDCommand.speed.rawValue,
        OBDCommand.readCodes.rawValue,
        "ATZ",
        "ATE0",
        "ATL0",
        "ATS0",
        "ATI",
        "ATDP"
    ]

    func testQueuePolicyRejectsAtLimit() {
        XCTAssertTrue(ELM327Client.canEnqueue(queuedCount: ELM327Client.maxQueuedCommands - 1))
        XCTAssertFalse(ELM327Client.canEnqueue(queuedCount: ELM327Client.maxQueuedCommands))
    }

    func testBoundedQueueRejectsOverflow() async throws {
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport)
        try await client.connect(host: "127.0.0.1", port: 35000)

        let totalCommands = ELM327Client.maxQueuedCommands + 2
        var tasks: [Task<String, Error>] = []
        for index in 0..<totalCommands {
            let command = validCommands[index % validCommands.count]
            tasks.append(Task { try await client.send(command) })
            let expectedQueued = min(index, ELM327Client.maxQueuedCommands)
            try await waitUntil { client.queuedCommandCount() == expectedQueued }
        }

        let overflow = tasks[totalCommands - 1]
        let overflowResolved = expectation(description: "queue overflow resolved")
        let observer = Task {
            defer { overflowResolved.fulfill() }
            do {
                _ = try await overflow.value
                XCTFail("Expected queueFull for queue overflow")
            } catch let error as ELMError {
                guard case .queueFull = error else {
                    return XCTFail("Expected queueFull, got \(error)")
                }
            } catch {
                return XCTFail("Expected ELMError.queueFull, got \(error)")
            }
        }
        await fulfillment(of: [overflowResolved], timeout: 1)
        observer.cancel()

        XCTAssertEqual(transport.sentCommands().count, 1)

        for task in tasks.prefix(totalCommands - 1) {
            task.cancel()
        }
        await client.disconnect()
        for task in tasks.prefix(totalCommands - 1) {
            do {
                _ = try await task.value
                XCTFail("Expected accepted task to fail after disconnect")
            } catch {
            }
        }
        XCTAssertGreaterThanOrEqual(transport.cancelCount, 1)
    }

    func testQueuedCommandStartsAfterActiveResponse() async throws {
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport)
        try await client.connect(host: "127.0.0.1", port: 35000)

        let first = Task { try await client.send(OBDCommand.rpm.rawValue) }
        try await waitUntil { transport.sentCommands().count == 1 }
        let second = Task { try await client.send(OBDCommand.coolant.rawValue) }
        try await waitUntil { transport.sentCommands().count == 1 && client.queuedCommandCount() == 1 }

        transport.completeNextSend()
        try await Task.sleep(nanoseconds: 20_000_000)
        transport.emitReceive(.data(Data("410C1AF8>".utf8)))
        try await waitUntil { transport.sentCommands().count == 2 }

        transport.completeNextSend()
        try await Task.sleep(nanoseconds: 20_000_000)
        transport.emitReceive(.data(Data("410538>".utf8)))

        let firstResponse = try await first.value
        let secondResponse = try await second.value
        XCTAssertEqual(firstResponse, "410C1AF8>")
        XCTAssertEqual(secondResponse, "410538>")
        XCTAssertEqual(transport.sentCommands(), ["010C", "0105"])

        await client.disconnect()
    }

    func testConnectRejectsNonLocalHost() async throws {
        let client = ELM327Client(transport: FakeELMTransport())
        do {
            try await client.connect(host: "example.com", port: 35000)
            XCTFail("Expected invalidAddress for non-local host")
        } catch let error as ELMError {
            guard case .invalidAddress = error else {
                return XCTFail("Expected invalidAddress, got \(error)")
            }
        } catch {
            return XCTFail("Expected ELMError.invalidAddress, got \(error)")
        }
    }

    func testSendRejectsUnsupportedCommand() async throws {
        let client = ELM327Client(transport: FakeELMTransport())
        do {
            _ = try await client.send("04")
            XCTFail("Expected invalidCommand for unsupported service")
        } catch let error as ELMError {
            guard case .invalidCommand = error else {
                return XCTFail("Expected invalidCommand, got \(error)")
            }
        } catch {
            return XCTFail("Expected ELMError.invalidCommand, got \(error)")
        }
    }

    func testForbiddenCommandsRemainBlocked() async throws {
        let client = ELM327Client(transport: FakeELMTransport())
        for command in ["04", "08", "2F", "ATCR"] {
            do {
                _ = try await client.send(command)
                XCTFail("Expected \(command) to be rejected")
            } catch let error as ELMError {
                guard case .invalidCommand = error else {
                    return XCTFail("Expected invalidCommand for \(command), got \(error)")
                }
            } catch {
                return XCTFail("Expected ELMError.invalidCommand for \(command), got \(error)")
            }
        }
    }

    private func waitUntil(timeout: TimeInterval = 1.0, condition: () async -> Bool) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await condition() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Condition was not met before timeout")
    }

    private func waitForStatus(
        _ client: ELM327Client,
        equals expected: String,
        timeout: TimeInterval = 1.0
    ) async throws {
        try await waitUntil(timeout: timeout) {
            await MainActor.run { client.status == expected }
        }
    }

    private func waitForStatus(
        _ client: ELM327Client,
        containing expected: String,
        timeout: TimeInterval = 1.0
    ) async throws {
        try await waitUntil(timeout: timeout) {
            await MainActor.run { client.status.contains(expected) }
        }
    }

    func testAdapterInitiatedCloseFailsPendingCommandAndDisconnects() async throws {
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport)
        try await client.connect(host: "127.0.0.1", port: 35000)

        let task = Task { try await client.send(OBDCommand.rpm.rawValue) }
        try await waitUntil { transport.sentCommands() == ["010C"] }
        transport.completeNextSend()

        transport.emitReceive(.closed(nil))

        do {
            _ = try await task.value
            XCTFail("Expected connection failure")
        } catch let error as ELMError {
            guard case .connectionFailed(let message) = error else {
                return XCTFail("Expected connectionFailed, got \(error)")
            }
            XCTAssertEqual(message, "Соединение закрыто адаптером.")
        }

        try await waitForStatus(client, equals: "Ошибка соединения: Соединение закрыто адаптером.")
        XCTAssertEqual(client.queuedCommandCount(), 0)
        let connected = await MainActor.run { client.isConnected }
        XCTAssertFalse(connected)
        XCTAssertGreaterThanOrEqual(transport.cancelCount, 1)
    }

    func testConnectionTimeoutFailsConnectAndCleansUp() async throws {
        let transport = FakeELMTransport(automaticallyReady: false)
        let client = ELM327Client(transport: transport, connectTimeout: 0.05, commandTimeout: 1)

        do {
            try await client.connect(host: "127.0.0.1", port: 35000)
            XCTFail("Expected connect timeout")
        } catch let error as ELMError {
            guard case .timeout(let message) = error else {
                return XCTFail("Expected timeout, got \(error)")
            }
            XCTAssertTrue(message.contains("Подключение к адаптеру"))
        }

        try await waitForStatus(client, containing: "Подключение к адаптеру")
        let connected = await MainActor.run { client.isConnected }
        XCTAssertFalse(connected)
        XCTAssertGreaterThanOrEqual(transport.cancelCount, 1)
        XCTAssertEqual(transport.connectCount, 1)
    }

    func testCommandTimeoutDisconnectsAndClearsPendingQueue() async throws {
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport, connectTimeout: 1, commandTimeout: 0.05)
        try await client.connect(host: "127.0.0.1", port: 35000)

        let first = Task { try await client.send(OBDCommand.rpm.rawValue) }
        try await waitUntil { transport.sentCommands() == ["010C"] }
        let second = Task { try await client.send(OBDCommand.coolant.rawValue) }
        try await waitUntil { client.queuedCommandCount() == 1 }
        transport.completeNextSend()

        do {
            _ = try await first.value
            XCTFail("Expected timeout")
        } catch let error as ELMError {
            guard case .timeout = error else {
                return XCTFail("Expected timeout, got \(error)")
            }
        }

        do {
            _ = try await second.value
            XCTFail("Expected queued command to fail after timeout teardown")
        } catch let error as ELMError {
            switch error {
            case .timeout, .disconnected, .connectionFailed, .cancelled:
                break
            default:
                XCTFail("Expected terminal teardown error, got \(error)")
            }
        } catch {
            XCTFail("Expected ELMError, got \(error)")
        }

        XCTAssertEqual(transport.sentCommands(), ["010C"])
        XCTAssertEqual(client.queuedCommandCount(), 0)
        try await waitForStatus(client, containing: "не получила ответ")
        let connected = await MainActor.run { client.isConnected }
        XCTAssertFalse(connected)
        XCTAssertGreaterThanOrEqual(transport.cancelCount, 1)
    }

    func testReconnectAfterAdapterCloseAllowsCleanSession() async throws {
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport)
        try await client.connect(host: "127.0.0.1", port: 35000)

        let first = Task { try await client.send(OBDCommand.rpm.rawValue) }
        try await waitUntil { transport.sentCommands() == ["010C"] }
        transport.completeNextSend()
        transport.emitReceive(.closed(nil))
        _ = try? await first.value
        try await waitForStatus(client, equals: "Ошибка соединения: Соединение закрыто адаптером.")

        try await client.connect(host: "127.0.0.1", port: 35000)
        try await waitForStatus(client, equals: "Соединение установлено")
        let second = Task { try await client.send(OBDCommand.coolant.rawValue) }
        try await waitUntil { transport.sentCommands() == ["010C", "0105"] }
        transport.completeNextSend()
        transport.emitReceive(.data(Data("410538>".utf8)))

        let response = try await second.value
        XCTAssertEqual(response, "410538>")
        XCTAssertEqual(transport.connectCount, 2)
    }

    func testReconnectAfterCommandTimeoutStartsNewGeneration() async throws {
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport, connectTimeout: 1, commandTimeout: 0.05)
        try await client.connect(host: "127.0.0.1", port: 35000)

        let timedOut = Task { try await client.send(OBDCommand.rpm.rawValue) }
        try await waitUntil { transport.sentCommands() == ["010C"] }
        transport.completeNextSend()
        _ = try? await timedOut.value

        try await client.connect(host: "127.0.0.1", port: 35000)
        try await waitForStatus(client, equals: "Соединение установлено")
        let second = Task { try await client.send(OBDCommand.speed.rawValue) }
        try await waitUntil { transport.sentCommands() == ["010C", "010D"] }
        transport.completeNextSend()
        transport.emitReceive(.data(Data("410D00>".utf8)))

        let secondResponse = try await second.value
        XCTAssertEqual(secondResponse, "410D00>")
        XCTAssertEqual(client.queuedCommandCount(), 0)
        XCTAssertEqual(transport.connectCount, 2)
    }

    func testLateResponseAfterReconnectDoesNotResolveNewCommand() async throws {
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport)
        try await client.connect(host: "127.0.0.1", port: 35000)

        let first = Task { try await client.send(OBDCommand.rpm.rawValue) }
        try await waitUntil { transport.sentCommands() == ["010C"] }
        transport.completeNextSend()

        // Close generation 1. The fake retains the generation-1 receive callback
        // so the test can replay a stale frame later.
        transport.emitReceive(.closed(nil))
        do {
            _ = try await first.value
            XCTFail("Expected old-session command to fail on adapter close")
        } catch let error as ELMError {
            guard case .connectionFailed = error else {
                return XCTFail("Expected connectionFailed, got \(error)")
            }
        }
        try await waitForStatus(client, equals: "Ошибка соединения: Соединение закрыто адаптером.")
        let disconnected = await MainActor.run { client.isConnected }
        XCTAssertFalse(disconnected)

        // Explicit reconnect creates generation 2.
        try await client.connect(host: "127.0.0.1", port: 35000)
        try await waitForStatus(client, equals: "Соединение установлено")
        let second = Task { try await client.send(OBDCommand.coolant.rawValue) }
        try await waitUntil { transport.sentCommands() == ["010C", "0105"] }
        transport.completeNextSend()
        try await waitUntil { client.queuedCommandCount() == 0 && transport.sentCommands() == ["010C", "0105"] }

        final class Flag: @unchecked Sendable {
            private let lock = NSLock()
            private var value = false
            func set() { lock.lock(); value = true; lock.unlock() }
            func get() -> Bool { lock.lock(); defer { lock.unlock() }; return value }
        }
        let resolved = Flag()
        let monitor = Task<Result<String, Error>, Never> {
            let result = await second.result
            resolved.set()
            return result
        }

        // Replay the stale frame through the captured generation-1 callback, not
        // through the current generation-2 receive handler.
        transport.emitReceive(.data(Data("410C1AF8>".utf8)), fromConnection: 1)
        // Negative-proof window: there is no positive state transition to await
        // for "did not resolve", so allow the generation-1 callback to run and die.
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertFalse(resolved.get(), "Stale generation-1 frame must not resolve the generation-2 command")
        XCTAssertEqual(transport.sentCommands(), ["010C", "0105"])
        let afterStale = await MainActor.run { (client.isConnected, client.status) }
        XCTAssertTrue(afterStale.0)
        XCTAssertEqual(afterStale.1, "Соединение установлено")

        // Valid generation-2 response resolves the command.
        transport.emitReceive(.data(Data("410538>".utf8)))
        let result = await monitor.value
        switch result {
        case .success(let response):
            XCTAssertEqual(response, "410538>")
        case .failure(let error):
            XCTFail("Expected successful response after valid frame, got \(error)")
        }
        XCTAssertEqual(transport.connectCount, 2)
    }
    func testReconnectDoesNotDuplicateInFlightCommandSend() async throws {
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport)
        try await client.connect(host: "127.0.0.1", port: 35000)

        let first = Task { try await client.send(OBDCommand.rpm.rawValue) }
        try await waitUntil { transport.sentCommands() == ["010C"] }
        // Intentionally do not complete the first send; force transport failure.
        transport.emitReceive(.failed(.receiveFailed("socket closed")))

        do {
            _ = try await first.value
            XCTFail("Expected connection failure")
        } catch let error as ELMError {
            guard case .connectionFailed = error else {
                return XCTFail("Expected connectionFailed, got \(error)")
            }
        }
        // The first command's send completion is stale after teardown. Drain it so
        // the later completeNextSend() targets the second command's completion.
        transport.discardPendingSendCompletions()

        try await client.connect(host: "127.0.0.1", port: 35000)
        try await waitForStatus(client, equals: "Соединение установлено")
        let connected = await MainActor.run { client.isConnected }
        XCTAssertTrue(connected)
        XCTAssertEqual(client.queuedCommandCount(), 0)
        XCTAssertEqual(transport.sentCommands(), ["010C"])

        let second = Task { try await client.send(OBDCommand.coolant.rawValue) }
        try await waitUntil { transport.sentCommands() == ["010C", "0105"] }
        transport.completeNextSend()
        transport.emitReceive(.data(Data("410538>".utf8)))
        let secondResponse = try await second.value
        XCTAssertEqual(secondResponse, "410538>")
        XCTAssertEqual(transport.connectCount, 2)
    }

    func testClosedConnectionRejectsNewCommandsUntilReconnect() async throws {
        let transport = FakeELMTransport()
        let client = ELM327Client(transport: transport)
        try await client.connect(host: "127.0.0.1", port: 35000)

        let first = Task { try await client.send(OBDCommand.rpm.rawValue) }
        try await waitUntil { transport.sentCommands() == ["010C"] }
        transport.completeNextSend()
        transport.emitReceive(.closed(nil))
        _ = try? await first.value
        try await waitForStatus(client, equals: "Ошибка соединения: Соединение закрыто адаптером.")

        do {
            _ = try await client.send(OBDCommand.coolant.rawValue)
            XCTFail("Expected notConnected")
        } catch let error as ELMError {
            guard case .notConnected = error else {
                return XCTFail("Expected notConnected, got \(error)")
            }
        }

        let connected = await MainActor.run { client.isConnected }
        XCTAssertFalse(connected)
        XCTAssertEqual(transport.sentCommands(), ["010C"])
    }
}
