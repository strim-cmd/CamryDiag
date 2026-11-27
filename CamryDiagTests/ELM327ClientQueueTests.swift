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
}
