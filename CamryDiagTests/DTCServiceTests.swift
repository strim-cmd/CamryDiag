import XCTest
@testable import CamryDiag

final class DTCServiceTests: XCTestCase {
    func testReadsAllThreeServicesSequentially() async {
        let session = FakeDiagnosticSession()
        session.setResponse("4300000000000000>", for: OBDCommand.readCodes.rawValue)
        session.setResponse("4701013300000000>", for: OBDCommand.readPendingCodes.rawValue)
        session.setResponse("4A01000100000000>", for: OBDCommand.readPermanentCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertEqual(session.sentCommands, ["03", "07", "0A"])
        XCTAssertEqual(result[.stored], .empty)
        guard case .success(let pending) = result[.pending] else {
            return XCTFail("Expected pending .success, got \(result[.pending])")
        }
        XCTAssertEqual(pending.map(\.code), ["P0133"])
        XCTAssertEqual(pending.first?.category, .pending)
        guard case .success(let permanent) = result[.permanent] else {
            return XCTFail("Expected permanent .success, got \(result[.permanent])")
        }
        XCTAssertEqual(permanent.map(\.code), ["P0001"])
        XCTAssertEqual(permanent.first?.category, .permanent)
    }

    func testStoredFailureDoesNotDiscardPendingAndPermanent() async {
        let session = FakeDiagnosticSession()
        session.setError(ELMError.timeout("timed out"), for: OBDCommand.readCodes.rawValue)
        session.setUnsolicitedFrames(["4301042000000000>"], for: OBDCommand.readCodes.rawValue)
        session.setResponse("4701013300000000>", for: OBDCommand.readPendingCodes.rawValue)
        session.setResponse("4A01000100000000>", for: OBDCommand.readPermanentCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertEqual(result[.stored], .failed(.transport("timed out")))
        XCTAssertEqual(result[.pending].codes.map(\.code), ["P0133"])
        XCTAssertEqual(result[.permanent].codes.map(\.code), ["P0001"])
    }

    func testNoDataBecomesUnavailable() async {
        let session = FakeDiagnosticSession()
        session.setError(ELMError.noData(), for: OBDCommand.readPendingCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertEqual(result[.pending], .unavailable("NO DATA"))
    }

    func testNegativeResponseBecomesFailed() async {
        let session = FakeDiagnosticSession()
        session.setResponse("7F0311>", for: OBDCommand.readCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        guard case .failed(let failure) = result[.stored] else {
            return XCTFail("Expected stored .failed, got \(result[.stored])")
        }
        XCTAssertEqual(failure, .invalidResponse("отрицательный ответ NRC 11"))
    }

    func testMalformedResponseBecomesFailed() async {
        let session = FakeDiagnosticSession()
        session.setResponse("470101330000000>", for: OBDCommand.readPendingCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        guard case .failed(let failure) = result[.pending] else {
            return XCTFail("Expected pending .failed, got \(result[.pending])")
        }
        XCTAssertEqual(failure, .invalidResponse("Некорректный HEX-ответ адаптера."))
    }

    func testTimeoutBecomesFailed() async {
        let session = FakeDiagnosticSession()
        session.setError(ELMError.timeout("no prompt"), for: OBDCommand.readPermanentCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertEqual(result[.permanent], .failed(.transport("no prompt")))
    }

    func testEmptyIsOnlyFromPositiveResponse() async {
        let session = FakeDiagnosticSession()
        session.setResponse("4300000000000000>", for: OBDCommand.readCodes.rawValue)
        session.setError(ELMError.noData(), for: OBDCommand.readPendingCodes.rawValue)
        session.setResponse("7F0A11>", for: OBDCommand.readPermanentCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertEqual(result[.stored], .empty)
        XCTAssertEqual(result[.pending], .unavailable("NO DATA"))
        guard case .failed = result[.permanent] else {
            return XCTFail("Expected permanent .failed, got \(result[.permanent])")
        }
    }

    func testLiveDataRemainsAvailableAfterDTCFailure() async throws {
        let session = FakeDiagnosticSession()
        session.setError(ELMError.adapterError("CAN ERROR"), for: OBDCommand.readCodes.rawValue)
        session.setResponse("410C1AF8>", for: OBDCommand.rpm.rawValue)
        session.setResponse("410538>", for: OBDCommand.coolant.rawValue)
        session.setResponse("410D3C>", for: OBDCommand.speed.rawValue)

        let useCase = DiagnosticsUseCase(session: session)
        let dtc = await useCase.readCodes()
        let live = try await useCase.refreshLiveData()

        XCTAssertEqual(dtc[.stored], .failed(.adapter("CAN ERROR")))
        XCTAssertEqual(live.snapshot.rpm, 1726)
        XCTAssertEqual(live.snapshot.coolant, 16)
        XCTAssertEqual(live.snapshot.speed, 60)
    }

    func testCancellationDoesNotClearOtherCategories() async {
        let session = FakeDiagnosticSession()
        session.setError(ELMError.cancelled, for: OBDCommand.readCodes.rawValue)
        session.setResponse("4701013300000000>", for: OBDCommand.readPendingCodes.rawValue)

        let result = await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertEqual(result[.stored], .failed(.cancelled))
        XCTAssertEqual(result[.pending].codes.map(\.code), ["P0133"])
    }

    func testMode03IsNotDuplicatedInAllowList() {
        let commands = OBDCommand.allCases.map(\.rawValue)
        let client = ELM327Client(transport: FakeELMTransport())
        let allowed = Mirror(reflecting: client).children
            .first { $0.label == "allowedCommands" }?.value as? Set<String>

        XCTAssertEqual(commands.filter { $0 == OBDCommand.readCodes.rawValue }.count, 1)
        XCTAssertEqual(Set(commands).count, commands.count)
        XCTAssertNotNil(allowed)
        XCTAssertEqual(allowed?.contains(OBDCommand.readCodes.rawValue), true)
        XCTAssertEqual(allowed?.contains(OBDCommand.readPendingCodes.rawValue), true)
        XCTAssertEqual(allowed?.contains(OBDCommand.readPermanentCodes.rawValue), true)
        XCTAssertEqual(allowed?.contains("04"), false)
    }

    func testForbiddenModesAndWritesRemainBlocked() async {
        let client = ELM327Client(transport: FakeELMTransport())
        for command in ["02", "04", "08", "2F", "2F0100", "10", "11", "3E"] {
            await assertInvalidCommand(command, client: client)
        }
        await client.disconnect()
    }

    func testHeaderCommandsRemainBlocked() async {
        let client = ELM327Client(transport: FakeELMTransport())
        for command in ["ATH1", "ATSH", "ATMA", "ATCR"] {
            await assertInvalidCommand(command, client: client)
        }
        await client.disconnect()
    }

    func testLegacyDTCParserFixturesStillPass() {
        XCTAssertNoThrow(try OBDParserFixtures.verify())
    }

    func testNoAutomaticClearCommandIsSent() async {
        let session = FakeDiagnosticSession()
        session.setResponse("4300000000000000>", for: OBDCommand.readCodes.rawValue)

        _ = await DiagnosticsUseCase(session: session).readCodes()

        XCTAssertFalse(session.sentCommands.contains("04"))
        XCTAssertEqual(session.sentCommands, ["03", "07", "0A"])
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
