import Foundation
import XCTest
@testable import CamryDiag

final class DiagnosticReportBuilderTests: XCTestCase {
    private let builder = DiagnosticReportBuilder()
    private let startedAt = Date(timeIntervalSince1970: 1_700_000_000)
    private let generatedAt = Date(timeIntervalSince1970: 1_700_000_100)

    func testBuildsCompleteReportFromAllTypedResults() {
        let codes = [DiagnosticCode(code: "P0133", category: .stored)]
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                sessionStartedAt: startedAt,
                generatedAt: generatedAt,
                connection: connection(isConnected: true),
                initialization: successfulInitialization(),
                initializationLog: DiagnosticLog(text: "Инициализация завершена"),
                pidSupport: completedPIDSupport(),
                cachedPIDSupport: completedPIDSupport(),
                pidLog: DiagnosticLog(text: "PID поддержка получена"),
                liveData: liveResult(
                    parameters: [
                        reading(
                            id: .engineRPM,
                            support: .supported,
                            read: .value(decoded(.engineRPM, value: 1726, at: generatedAt))
                        ),
                        reading(
                            id: .coolantTemperature,
                            support: .supported,
                            read: .value(decoded(.coolantTemperature, value: 90, at: generatedAt))
                        ),
                        reading(
                            id: .vehicleSpeed,
                            support: .supported,
                            read: .value(decoded(.vehicleSpeed, value: 60, at: generatedAt))
                        )
                    ],
                    log: DiagnosticLog(text: "Live Data прочитана")
                ),
                dtc: dtcResult(
                    states: [
                        .stored: .success(codes),
                        .pending: .empty,
                        .permanent: .empty
                    ],
                    logs: categoryLogs("DTC прочитаны")
                ),
                freezeFrame: freezeFrameSuccess()
            )
        )

        XCTAssertEqual(report.session.startedAt, startedAt)
        XCTAssertEqual(report.session.generatedAt, generatedAt)
        XCTAssertTrue(report.session.connection.isConnected)
        XCTAssertEqual(report.session.connection.status, "Подключено")
        XCTAssertEqual(report.session.adapterIdentification, "ELM327 v1.5")
        XCTAssertEqual(report.session.protocolBefore, "ISO 15765-4 (CAN 11/500)")
        XCTAssertEqual(report.session.protocolAfter, "ISO 15765-4 (CAN 11/500)")
        XCTAssertNil(report.session.ecuIdentifier)

        XCTAssertEqual(report.initialization.state, .initialized)
        XCTAssertEqual(report.initialization.status, .success)
        XCTAssertEqual(report.initialization.ecuCommunication, .responded)
        XCTAssertEqual(report.initialization.ecuRawResponse, "7F 01 00")
        XCTAssertEqual(report.initialization.commands.map(\.sequence), [1])
        XCTAssertEqual(report.initialization.transcript.first?.command, "ATZ")

        XCTAssertEqual(report.pidDiscovery.state, .completed)
        XCTAssertEqual(report.pidDiscovery.status, .success)
        XCTAssertEqual(report.pidDiscovery.supportedPIDs, [0x0C])
        XCTAssertEqual(report.pidDiscovery.processedRanges.count, 1)
        XCTAssertTrue(report.pidDiscovery.unconfirmedRanges.isEmpty)
        XCTAssertTrue(report.pidDiscovery.cache.hasCachedReport)
        XCTAssertEqual(report.pidDiscovery.cache.supportedPIDCount, 1)

        XCTAssertEqual(report.liveData.status, .success)
        XCTAssertEqual(report.liveData.parameters.count, 3)
        XCTAssertEqual(report.liveData.parameters.first(where: { $0.id == .engineRPM })?.value, 1726)
        XCTAssertEqual(report.liveData.parameters.first(where: { $0.id == .engineRPM })?.status, .success)
        XCTAssertEqual(report.liveData.readAt, generatedAt)

        XCTAssertEqual(report.dtc.status, .success)
        XCTAssertEqual(report.dtc.categories.map(\.category), DTCCategory.allCases)
        XCTAssertEqual(report.dtc.categories[0].codes, codes)
        XCTAssertEqual(report.dtc.categories[0].count, 1)
        XCTAssertEqual(report.dtc.categories[1].status, .noErrors)
        XCTAssertEqual(report.dtc.categories[2].status, .noErrors)

        XCTAssertEqual(report.freezeFrame.status, .success)
        XCTAssertEqual(report.freezeFrame.support, .supported)
        XCTAssertEqual(report.freezeFrame.frame, 1)
        XCTAssertEqual(report.freezeFrame.dtc?.code, "P0133")
        XCTAssertEqual(report.freezeFrame.supportedPIDs, [0x0C])
        XCTAssertEqual(report.freezeFrame.parameters.first?.value, 1726)

        XCTAssertTrue(report.issues.isEmpty)
        XCTAssertEqual(report.logs.map(\.stage), [
            .initialization,
            .pidDiscovery,
            .liveData,
            .storedDTC,
            .pendingDTC,
            .permanentDTC,
            .freezeFrame
        ])
        XCTAssertEqual(report.logs.map(\.text), [
            "Инициализация завершена",
            "PID поддержка получена",
            "Live Data прочитана",
            "DTC прочитаны",
            "DTC прочитаны",
            "DTC прочитаны",
            "Freeze frame прочитан"
        ])
    }

    func testEmptyReportDoesNotFabricateValues() {
        let report = builder.makeReport(from: DiagnosticReportInputs())

        XCTAssertEqual(report.initialization.status, .notAttempted)
        XCTAssertEqual(report.pidDiscovery.status, .notAttempted)
        XCTAssertEqual(report.liveData.status, .notAttempted)
        XCTAssertEqual(report.dtc.status, .notAttempted)
        XCTAssertEqual(report.freezeFrame.status, .notAttempted)
        XCTAssertEqual(report.freezeFrame.support, .unconfirmed)
        XCTAssertTrue(report.liveData.parameters.allSatisfy { $0.value == nil })
        XCTAssertTrue(report.liveData.parameters.allSatisfy { $0.status == .notAttempted })
        XCTAssertTrue(report.dtc.categories.allSatisfy { $0.status == .notAttempted })
        XCTAssertTrue(report.issues.isEmpty)
    }

    func testFailedInitializationIsReportedAsReadFailedWithRawResponse() {
        let failure = AdapterInitializationFailure.canError("CAN ERROR")
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                initialization: AdapterInitializationReport(
                    state: .adapterError(failure),
                    adapterIdentification: nil,
                    protocolBefore: nil,
                    protocolAfter: nil,
                    ecuCommunication: .negativeResponse,
                    ecuRawResponse: "7F 01 12",
                    failure: failure,
                    commands: [
                        AdapterInitializationCommandResult(
                            sequence: 1,
                            command: "ATSP0",
                            rawResponses: ["CAN ERROR>"],
                            outcome: .failed(.canError("CAN ERROR"))
                        )
                    ],
                    transcript: [],
                    startedAt: startedAt,
                    finishedAt: generatedAt
                )
            )
        )

        XCTAssertEqual(report.initialization.status, .readFailed("CAN ERROR"))
        XCTAssertEqual(report.initialization.ecuRawResponse, "7F 01 12")
        XCTAssertEqual(report.initialization.commands.first?.outcome.reportStatus, .readFailed("CAN ERROR"))
        XCTAssertTrue(report.issues.contains {
            $0.stage == .initialization && $0.severity == .error && $0.message.contains("7F 01 12")
        })
    }

    func testPartiallyInitializedDoesNotDuplicateFailureIssues() {
        let failure = AdapterInitializationFailure.noData
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                initialization: AdapterInitializationReport(
                    state: .partiallyInitialized(failure),
                    adapterIdentification: "ELM327 v1.5",
                    protocolBefore: nil,
                    protocolAfter: nil,
                    ecuCommunication: .noData,
                    failure: failure,
                    commands: [
                        AdapterInitializationCommandResult(
                            sequence: 1,
                            command: "0100",
                            rawResponses: ["NO DATA"],
                            outcome: .failed(.noData)
                        )
                    ],
                    transcript: [],
                    startedAt: startedAt,
                    finishedAt: generatedAt
                )
            )
        )

        XCTAssertEqual(report.initialization.status, .unknown("NO DATA"))
        XCTAssertEqual(report.issues.filter({ $0.stage == .initialization && $0.message == "NO DATA" }).count, 1)
        XCTAssertTrue(report.issues.allSatisfy { $0.severity != .error })
    }

    func testNoDataWithRawResponseDoesNotDuplicateInitializationIssue() {
        let failure = AdapterInitializationFailure.noData
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                initialization: AdapterInitializationReport(
                    state: .ecuCommunicationUnavailable(failure),
                    adapterIdentification: nil,
                    protocolBefore: nil,
                    protocolAfter: nil,
                    ecuCommunication: .noData,
                    ecuRawResponse: "7F 01 12",
                    failure: failure,
                    commands: [
                        AdapterInitializationCommandResult(
                            sequence: 1,
                            command: "0100",
                            rawResponses: ["NO DATA"],
                            outcome: .failed(.noData)
                        )
                    ],
                    transcript: [],
                    startedAt: startedAt,
                    finishedAt: generatedAt
                )
            )
        )

        let initializationIssues = report.issues.filter { $0.stage == .initialization }
        XCTAssertEqual(report.initialization.status, .readFailed("NO DATA"))
        XCTAssertEqual(initializationIssues.count, 1)
        XCTAssertEqual(initializationIssues.first?.message, "NO DATA; raw: 7F 01 12")
        XCTAssertEqual(initializationIssues.first?.severity, .error)
        XCTAssertEqual(initializationIssues.first?.source, "AdapterInitializationReport.state")
    }

    func testInitializationDeduplicatesRepeatedCommandFailure() {
        let failure = AdapterInitializationFailure.canError("CAN ERROR")
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                initialization: AdapterInitializationReport(
                    state: .adapterError(failure),
                    adapterIdentification: nil,
                    protocolBefore: nil,
                    protocolAfter: nil,
                    ecuCommunication: .failed(failure),
                    failure: failure,
                    commands: [
                        AdapterInitializationCommandResult(
                            sequence: 1,
                            command: "0100",
                            rawResponses: ["CAN ERROR"],
                            outcome: .failed(failure)
                        ),
                        AdapterInitializationCommandResult(
                            sequence: 2,
                            command: "0120",
                            rawResponses: ["CAN ERROR"],
                            outcome: .failed(failure)
                        )
                    ],
                    transcript: [],
                    startedAt: startedAt,
                    finishedAt: generatedAt
                )
            )
        )

        let initializationIssues = report.issues.filter { $0.stage == .initialization }
        XCTAssertEqual(initializationIssues.count, 1)
        XCTAssertEqual(initializationIssues.first?.source, "AdapterInitializationReport.state")
    }

    func testDeduplicatedInitializationIssueKeepsConsistentSeverity() {
        let failure = AdapterInitializationFailure.commandTimeout("команда не ответила")
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                initialization: AdapterInitializationReport(
                    state: .failed(failure),
                    adapterIdentification: nil,
                    protocolBefore: nil,
                    protocolAfter: nil,
                    ecuCommunication: .failed(failure),
                    ecuRawResponse: "7F 01 11",
                    failure: failure,
                    commands: [
                        AdapterInitializationCommandResult(
                            sequence: 1,
                            command: "0100",
                            rawResponses: ["7F 01 11"],
                            outcome: .failed(failure)
                        )
                    ],
                    transcript: [],
                    startedAt: startedAt,
                    finishedAt: generatedAt
                )
            )
        )

        let initializationIssues = report.issues.filter { $0.stage == .initialization }
        let canonicalMessages = Set(initializationIssues.map {
            $0.message.components(separatedBy: "; raw:").first ?? $0.message
        })
        XCTAssertEqual(canonicalMessages, ["команда не ответила"])
        XCTAssertTrue(initializationIssues.allSatisfy { $0.severity == .error })
        XCTAssertEqual(report.initialization.status, .readFailed("команда не ответила"))
    }

    func testPIDDiscoveryFailureIsReportedSeparatelyFromCache() {
        let failure = PIDSupportFailure.timeout("нет ответа")
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                initialization: successfulInitialization(),
                initializationLog: DiagnosticLog(text: "Инициализация завершена"),
                pidSupport: PIDSupportReport(
                    state: .failed(failure),
                    supportedPIDs: [],
                    processedRanges: [],
                    unconfirmedRanges: [],
                    failure: failure,
                    discoveredAt: nil
                ),
                cachedPIDSupport: completedPIDSupport(),
                pidLog: DiagnosticLog(text: "PID ошибка")
            )
        )

        XCTAssertEqual(report.pidDiscovery.status, .readFailed("нет ответа"))
        XCTAssertTrue(report.pidDiscovery.cache.hasCachedReport)
        XCTAssertEqual(report.pidDiscovery.cache.state, .some(.completed))
        XCTAssertEqual(report.pidDiscovery.cache.supportedPIDCount, 1)
        XCTAssertEqual(report.logs.map(\.stage), [.initialization, .pidDiscovery])
        XCTAssertTrue(report.issues.contains { $0.stage == .pidDiscovery && $0.severity == .error })
    }

    func testPIDDiscoveryInProgressSuppressesStaleCache() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                pidSupport: completedPIDSupport(),
                cachedPIDSupport: completedPIDSupport(),
                pidDiscoveryInProgress: true
            )
        )

        XCTAssertEqual(report.pidDiscovery.state, .discovering)
        XCTAssertEqual(report.pidDiscovery.status, .inProgress)
        XCTAssertTrue(report.pidDiscovery.supportedPIDs.isEmpty)
        XCTAssertFalse(report.pidDiscovery.cache.hasCachedReport)
    }

    func testInitializationInProgressIsReported() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                connection: connection(isConnected: true),
                initializationInProgress: true
            )
        )

        XCTAssertEqual(report.initialization.state, .initializing)
        XCTAssertEqual(report.initialization.status, .inProgress)
        XCTAssertNil(report.initialization.adapterIdentification)
        XCTAssertTrue(report.initialization.commands.isEmpty)
    }

    func testLiveDataInProgressSuppressesStaleValues() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                pidSupport: completedPIDSupport(),
                liveData: liveResult(
                    parameters: [
                        reading(
                            id: .engineRPM,
                            support: .supported,
                            read: .value(decoded(.engineRPM, value: 1726, at: generatedAt))
                        )
                    ]
                ),
                liveDataInProgress: true
            )
        )

        XCTAssertEqual(report.liveData.status, .inProgress)
        XCTAssertTrue(report.liveData.parameters.allSatisfy { $0.status == .inProgress })
        XCTAssertTrue(report.liveData.parameters.allSatisfy { $0.value == nil })
        XCTAssertNil(report.liveData.readAt)
    }

    func testLiveDataNotRequestedWithPIDSupportIsNotAttempted() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(pidSupport: completedPIDSupport())
        )

        let rpm = report.liveData.parameters.first(where: { $0.id == .engineRPM })
        XCTAssertEqual(report.liveData.status, .notAttempted)
        XCTAssertEqual(rpm?.support, .supported)
        XCTAssertEqual(rpm?.status, .notAttempted)
        XCTAssertNil(rpm?.value)
        XCTAssertNil(rpm?.unit)
    }

    func testLiveDataUnknownSupportReasonIsPreservedInAggregate() {
        let failure = PIDSupportFailure.timeout("нет ответа")
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                liveData: liveResult(
                    parameters: [
                        reading(
                            id: .engineRPM,
                            support: .discoveryIncomplete(failure),
                            read: .notRequested
                        )
                    ]
                )
            )
        )

        XCTAssertEqual(report.liveData.status, .unknown("нет ответа"))
        XCTAssertTrue(report.issues.contains {
            $0.stage == .liveData && $0.severity == .warning && $0.source == "LiveDataSnapshot.parameters[engineRPM]"
        })
    }

    func testLiveDataSuccessAndMissingParametersAreDistinct() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                liveData: liveResult(
                    parameters: [
                        reading(
                            id: .engineRPM,
                            support: .supported,
                            read: .value(decoded(.engineRPM, value: 1726, at: generatedAt))
                        ),
                        reading(
                            id: .coolantTemperature,
                            support: .unsupported,
                            read: .notRequested
                        )
                    ]
                )
            )
        )

        let rpm = report.liveData.parameters.first(where: { $0.id == .engineRPM })
        let coolant = report.liveData.parameters.first(where: { $0.id == .coolantTemperature })
        let speed = report.liveData.parameters.first(where: { $0.id == .vehicleSpeed })

        XCTAssertEqual(report.liveData.status, .success)
        XCTAssertEqual(rpm?.status, .success)
        XCTAssertEqual(rpm?.value, 1726)
        XCTAssertEqual(coolant?.status, .unavailable("PID не подтверждён поддерживаемым."))
        XCTAssertNil(coolant?.value)
        XCTAssertEqual(speed?.status, .notAttempted)
        XCTAssertNil(speed?.value)
    }

    func testLiveDataFailureMarksParametersFailed() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                liveData: liveResult(
                    parameters: [
                        reading(id: .engineRPM, support: .supported, read: .readError("CAN ERROR")),
                        reading(id: .coolantTemperature, support: .supported, read: .readError("CAN ERROR")),
                        reading(id: .vehicleSpeed, support: .supported, read: .readError("CAN ERROR"))
                    ]
                )
            )
        )

        XCTAssertEqual(report.liveData.status, .readFailed("CAN ERROR"))
        XCTAssertTrue(report.liveData.parameters.allSatisfy { $0.status == .readFailed("CAN ERROR") })
        XCTAssertTrue(report.issues.contains { $0.stage == .liveData && $0.severity == .error })
    }

    func testDTCStatesForAllCategoriesArePreserved() {
        let codes = [DiagnosticCode(code: "P0133", category: .stored)]
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                dtc: dtcResult(
                    states: [
                        .stored: .success(codes),
                        .pending: .empty,
                        .permanent: .empty
                    ]
                )
            )
        )

        XCTAssertEqual(report.dtc.categories.map(\.category), DTCCategory.allCases)
        XCTAssertEqual(report.dtc.categories[0].status, .success)
        XCTAssertEqual(report.dtc.categories[0].codes, codes)
        XCTAssertEqual(report.dtc.categories[0].count, 1)
        XCTAssertEqual(report.dtc.categories[1].status, .noErrors)
        XCTAssertEqual(report.dtc.categories[2].status, .noErrors)
        XCTAssertEqual(report.dtc.status, .success)
        XCTAssertTrue(report.issues.isEmpty)
    }

    func testDTCMixedStatesAreNotReportedAsSuccess() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                dtc: dtcResult(
                    states: [
                        .stored: .success([DiagnosticCode(code: "P0133", category: .stored)]),
                        .pending: .empty,
                        .permanent: .unavailable("NO DATA")
                    ]
                )
            )
        )

        XCTAssertEqual(report.dtc.categories[0].status, .success)
        XCTAssertEqual(report.dtc.categories[1].status, .noErrors)
        XCTAssertEqual(report.dtc.categories[2].status, .unavailable("NO DATA"))
        XCTAssertEqual(report.dtc.status, .unavailable("NO DATA"))
        XCTAssertTrue(report.issues.contains { $0.stage == .permanentDTC && $0.severity == .warning })
    }

    func testDTCPartialReadIsNotReportedAsNotAttempted() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                dtc: dtcResult(
                    states: [
                        .stored: .success([DiagnosticCode(code: "P0133", category: .stored)]),
                        .pending: .notRead,
                        .permanent: .notRead
                    ]
                )
            )
        )

        XCTAssertEqual(report.dtc.status, .unknown("Прочитано 1 из 3 категорий DTC"))
        XCTAssertEqual(report.dtc.categories[0].status, .success)
        XCTAssertEqual(report.dtc.categories[1].status, .notAttempted)
        XCTAssertEqual(report.dtc.categories[2].status, .notAttempted)
    }

    func testDTCCategoryTimestampsAndLogsArePreserved() {
        let storedAt = startedAt.addingTimeInterval(1)
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                dtc: dtcResult(
                    states: [
                        .stored: .empty,
                        .pending: .empty,
                        .permanent: .empty
                    ],
                    logs: categoryLogs("DTC прочитаны"),
                    readAtByCategory: [.stored: storedAt]
                )
            )
        )

        XCTAssertEqual(report.dtc.categories[0].readAt, storedAt)
        XCTAssertNotEqual(report.dtc.categories[1].readAt, storedAt)
        XCTAssertEqual(report.logs.filter({ $0.stage == .storedDTC }).first?.text, "DTC прочитаны")
        XCTAssertEqual(report.logs.filter({ $0.stage == .pendingDTC }).first?.text, "DTC прочитаны")
        XCTAssertEqual(report.logs.filter({ $0.stage == .permanentDTC }).first?.text, "DTC прочитаны")
    }

    func testDTCErrorIsReportedAsReadFailedForAllCategories() {
        let failure = DiagnosticFailure.adapter("CAN ERROR")
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                dtc: dtcResult(
                    states: [
                        .stored: .failed(failure),
                        .pending: .failed(failure),
                        .permanent: .failed(failure)
                    ]
                )
            )
        )

        XCTAssertEqual(report.dtc.status, .readFailed("Ошибка адаптера: CAN ERROR"))
        XCTAssertTrue(report.dtc.categories.allSatisfy { $0.readAt == nil })
        XCTAssertEqual(report.issues.filter { $0.severity == .error }.count, 3)
    }

    func testDTCLogFallbackUsesGenericStage() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(dtc: dtcResult(states: [:]))
        )

        XCTAssertEqual(report.logs.map(\.stage), [.dtc])
        XCTAssertEqual(report.logs.first?.text, " DTC ")
    }

    func testFreezeFrameSuccessPreservesValuesTimestampAndSource() {
        let snapshot = freezeSnapshot()
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                freezeFrame: FreezeFrameResult(
                    state: .success(snapshot),
                    log: DiagnosticLog(text: "Freeze frame прочитан"),
                    readAt: generatedAt
                )
            )
        )

        XCTAssertEqual(report.freezeFrame.status, .success)
        XCTAssertEqual(report.freezeFrame.support, .supported)
        XCTAssertEqual(report.freezeFrame.frame, 1)
        XCTAssertEqual(report.freezeFrame.dtc?.code, "P0133")
        XCTAssertEqual(report.freezeFrame.source?.displayText, "7E8")
        XCTAssertEqual(report.freezeFrame.receivedAt, snapshot.receivedAt)
        XCTAssertEqual(report.freezeFrame.readAt, generatedAt)
        XCTAssertEqual(report.freezeFrame.parameters.first?.value, 1726)
        XCTAssertEqual(report.freezeFrame.parameters.first?.status, .success)
    }

    func testFreezeFramePartialSnapshotIsNotFullSuccess() {
        let snapshot = partialFreezeSnapshot()
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                freezeFrame: FreezeFrameResult(
                    state: .success(snapshot),
                    log: DiagnosticLog(text: "Freeze frame частично"),
                    readAt: generatedAt
                )
            )
        )

        XCTAssertEqual(report.freezeFrame.support, .supported)
        XCTAssertEqual(report.freezeFrame.status, .unknown("Прочитано 1 из 2 параметров Mode 02"))
        XCTAssertEqual(report.freezeFrame.error, "Прочитано 1 из 2 параметров Mode 02")
        XCTAssertEqual(report.freezeFrame.parameters.filter({ $0.status == .success }).count, 1)
        XCTAssertEqual(report.freezeFrame.parameters.filter({ $0.status == .notAttempted }).count, 1)
    }

    func testFreezeFrameUnsupportedEvidenceIsNotHardcoded() {
        let snapshot = FreezeFrameSnapshot(
            frame: 1,
            dtc: nil,
            source: .reported("7E8"),
            parameters: [:],
            supportedPIDs: [],
            rawSupportResponse: "4200BE3EA813",
            receivedAt: generatedAt
        )
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                freezeFrame: FreezeFrameResult(
                    state: .success(snapshot),
                    log: DiagnosticLog(text: "Freeze frame"),
                    readAt: generatedAt
                )
            )
        )

        XCTAssertEqual(report.freezeFrame.support, .unsupported)
        XCTAssertEqual(report.freezeFrame.status, .unavailable("Нет подтверждённых значений Mode 02"))
    }

    func testFreezeFrameUnconfirmedWithoutEvidence() {
        let snapshot = FreezeFrameSnapshot(
            frame: 1,
            dtc: nil,
            source: .reported("7E8"),
            parameters: [:],
            supportedPIDs: [],
            rawSupportResponse: "",
            receivedAt: generatedAt
        )
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                freezeFrame: FreezeFrameResult(
                    state: .success(snapshot),
                    log: DiagnosticLog(text: "Freeze frame"),
                    readAt: generatedAt
                )
            )
        )

        XCTAssertEqual(report.freezeFrame.support, .unconfirmed)
        XCTAssertEqual(report.freezeFrame.status, .unavailable("Нет подтверждённых значений Mode 02"))
    }

    func testFreezeFrameUnavailableAndNoFrameAreNotReadFailures() {
        let unavailable = builder.makeReport(
            from: DiagnosticReportInputs(
                freezeFrame: FreezeFrameResult(
                    state: .unavailable("NO DATA"),
                    log: DiagnosticLog(text: "Нет данных"),
                    readAt: generatedAt
                )
            )
        )
        let noFrame = builder.makeReport(
            from: DiagnosticReportInputs(
                freezeFrame: FreezeFrameResult(
                    state: .noFrame(2),
                    log: DiagnosticLog(text: "Кадр пуст"),
                    readAt: generatedAt
                )
            )
        )

        XCTAssertEqual(unavailable.freezeFrame.status, .unavailable("NO DATA"))
        XCTAssertEqual(noFrame.freezeFrame.status, .unavailable("Кадр 2 не содержит сохранённых данных"))
        XCTAssertEqual(unavailable.freezeFrame.support, .unconfirmed)
        XCTAssertTrue(unavailable.issues.allSatisfy { $0.severity != .error })
        XCTAssertTrue(noFrame.issues.allSatisfy { $0.severity != .error })
    }

    func testFreezeFrameFailureIsReportedAsReadFailed() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                freezeFrame: FreezeFrameResult(
                    state: .failed(.adapter("CAN ERROR")),
                    log: DiagnosticLog(text: "Ошибка"),
                    readAt: generatedAt
                )
            )
        )

        XCTAssertEqual(report.freezeFrame.status, .readFailed("Ошибка адаптера: CAN ERROR"))
        XCTAssertEqual(report.freezeFrame.error, "Ошибка адаптера: CAN ERROR")
        XCTAssertTrue(report.issues.contains { $0.stage == .freezeFrame && $0.severity == .error })
    }

    func testLogsAreGroupedByStage() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                initializationLog: DiagnosticLog(text: "ATZ"),
                pidLog: DiagnosticLog(text: "0100"),
                liveData: liveResult(parameters: []),
                dtc: dtcResult(states: [:], logs: categoryLogs("DTC")),
                freezeFrame: FreezeFrameResult(
                    state: .notRead,
                    log: DiagnosticLog(text: "кадр"),
                    readAt: generatedAt
                )
            )
        )

        XCTAssertEqual(report.logs.map(\.stage), [
            .initialization,
            .pidDiscovery,
            .liveData,
            .storedDTC,
            .pendingDTC,
            .permanentDTC,
            .freezeFrame
        ])
        XCTAssertEqual(report.logs.map(\.text), [
            "ATZ",
            "0100",
            " Live Data ",
            "DTC",
            "DTC",
            "DTC",
            "кадр"
        ])
    }

    func testTimestampsArePreservedAcrossSections() {
        let pidDiscoveredAt = startedAt.addingTimeInterval(1)
        let liveReceivedAt = startedAt.addingTimeInterval(2)
        let dtcReadAt = startedAt.addingTimeInterval(3)
        let freezeReadAt = startedAt.addingTimeInterval(4)
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                sessionStartedAt: startedAt,
                generatedAt: generatedAt,
                initialization: successfulInitialization(),
                pidSupport: PIDSupportReport(
                    state: .completed,
                    supportedPIDs: [0x0C],
                    processedRanges: [],
                    unconfirmedRanges: [],
                    failure: nil,
                    discoveredAt: pidDiscoveredAt
                ),
                liveData: liveResult(
                    parameters: [
                        reading(
                            id: .engineRPM,
                            support: .supported,
                            read: .value(decoded(.engineRPM, value: 1726, at: liveReceivedAt))
                        )
                    ]
                ),
                dtc: dtcResult(states: [:], readAt: dtcReadAt),
                freezeFrame: freezeFrameSuccess(readAt: freezeReadAt)
            )
        )

        XCTAssertEqual(report.session.startedAt, startedAt)
        XCTAssertEqual(report.session.generatedAt, generatedAt)
        XCTAssertEqual(report.initialization.startedAt, startedAt)
        XCTAssertEqual(report.initialization.finishedAt, generatedAt)
        XCTAssertEqual(report.pidDiscovery.discoveredAt, pidDiscoveredAt)
        XCTAssertEqual(report.liveData.readAt, liveReceivedAt)
        XCTAssertEqual(report.dtc.readAt, dtcReadAt)
        XCTAssertEqual(report.freezeFrame.readAt, freezeReadAt)
    }

    func testErrorSeverityAndIssueSourceArePreserved() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                liveData: liveResult(
                    parameters: [
                        reading(id: .engineRPM, support: .supported, read: .readError("CAN ERROR"))
                    ]
                )
            )
        )

        XCTAssertTrue(report.issues.contains {
            $0.stage == .liveData
                && $0.severity == .error
                && $0.source == "LiveDataSnapshot.parameters[engineRPM]"
                && $0.message == "CAN ERROR"
        })
    }

    func testGeneratedAtIsDeterministicWhenSupplied() {
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                sessionStartedAt: startedAt,
                generatedAt: generatedAt
            )
        )

        XCTAssertEqual(report.session.startedAt, startedAt)
        XCTAssertEqual(report.session.generatedAt, generatedAt)
    }

    private func connection(isConnected: Bool) -> DiagnosticConnectionState {
        DiagnosticConnectionState(isConnected: isConnected, status: isConnected ? "Подключено" : "Не подключено")
    }

    private func successfulInitialization() -> AdapterInitializationReport {
        AdapterInitializationReport(
            state: .initialized,
            adapterIdentification: "ELM327 v1.5",
            protocolBefore: "ISO 15765-4 (CAN 11/500)",
            protocolAfter: "ISO 15765-4 (CAN 11/500)",
            ecuCommunication: .responded,
            ecuRawResponse: "7F 01 00",
            failure: nil,
            commands: [
                AdapterInitializationCommandResult(
                    sequence: 1,
                    command: "ATZ",
                    rawResponses: ["ELM327 v1.5>"],
                    outcome: .succeeded
                )
            ],
            transcript: [
                AdapterTranscriptEntry(command: "ATZ", rawResponses: ["ELM327 v1.5>"])
            ],
            startedAt: startedAt,
            finishedAt: generatedAt
        )
    }

    private func completedPIDSupport() -> PIDSupportReport {
        PIDSupportReport(
            state: .completed,
            supportedPIDs: [0x0C],
            processedRanges: [
                PIDRangeDiscovery(
                    command: "0100",
                    firstPID: 0x00,
                    lastPID: 0x20,
                    status: .completed(hasNextRange: false),
                    rawResponse: "4100BE3EA813"
                )
            ],
            unconfirmedRanges: [],
            failure: nil,
            discoveredAt: startedAt
        )
    }

    private func decoded(_ id: OBDParameterID, value: Double, at: Date) -> OBDDecodedValue {
        OBDDecodedValue(
            id: id,
            value: value,
            unit: OBDMetadataCatalog.metadata(for: id)?.standard.unit,
            rawResponse: "41\(String(format: "%02X", OBDMetadataCatalog.metadata(for: id)?.standard.pid ?? 0))",
            rawBytes: [],
            decoderID: "test.decoder",
            decodedAt: at
        )
    }

    private func reading(
        id: OBDParameterID,
        support: PIDSupportStatus,
        read: PIDReadState
    ) -> PIDParameterReading {
        PIDParameterReading(
            id: id,
            metadata: OBDMetadataCatalog.metadata(for: id)!,
            support: support,
            read: read
        )
    }

    private func liveResult(
        parameters: [PIDParameterReading],
        log: DiagnosticLog = DiagnosticLog(text: " Live Data ")
    ) -> LiveDataResult {
        LiveDataResult(
            snapshot: LiveDataSnapshot(
                rpm: nil,
                coolant: nil,
                speed: nil,
                parameters: Dictionary(uniqueKeysWithValues: parameters.map { ($0.id, $0) })
            ),
            log: log
        )
    }

    private func dtcResult(
        states: [DTCCategory: DTCReadState],
        readAt: Date = Date(timeIntervalSince1970: 1_700_000_200),
        logs: [DTCCategory: DiagnosticLog]? = nil,
        readAtByCategory: [DTCCategory: Date]? = nil
    ) -> DTCResult {
        DTCResult(
            states: states,
            readAt: readAt,
            log: DiagnosticLog(text: " DTC "),
            logs: logs,
            readAtByCategory: readAtByCategory
        )
    }

    private func categoryLogs(_ text: String) -> [DTCCategory: DiagnosticLog] {
        Dictionary(uniqueKeysWithValues: DTCCategory.allCases.map { ($0, DiagnosticLog(text: text)) })
    }

    private func freezeFrameSuccess(
        readAt: Date = Date(timeIntervalSince1970: 1_700_000_300)
    ) -> FreezeFrameResult {
        FreezeFrameResult(
            state: .success(freezeSnapshot()),
            log: DiagnosticLog(text: "Freeze frame прочитан"),
            readAt: readAt
        )
    }

    private func freezeSnapshot() -> FreezeFrameSnapshot {
        let metadata = OBDMetadataCatalog.metadata(for: .engineRPM)!
        let value = FreezeFrameValue(
            decoded: decoded(.engineRPM, value: 1726, at: generatedAt),
            frame: 1,
            pid: metadata.standard.pid
        )
        let parameter = FreezeFrameParameter(
            id: .engineRPM,
            pid: metadata.standard.pid,
            metadata: metadata,
            support: .supported,
            read: .success(value)
        )
        return FreezeFrameSnapshot(
            frame: 1,
            dtc: DiagnosticCode(code: "P0133", category: .stored),
            source: .reported("7E8"),
            parameters: [.engineRPM: parameter],
            supportedPIDs: [metadata.standard.pid],
            rawSupportResponse: "4200BE3EA813",
            receivedAt: generatedAt
        )
    }

    private func partialFreezeSnapshot() -> FreezeFrameSnapshot {
        let rpmMetadata = OBDMetadataCatalog.metadata(for: .engineRPM)!
        let coolantMetadata = OBDMetadataCatalog.metadata(for: .coolantTemperature)!
        let value = FreezeFrameValue(
            decoded: decoded(.engineRPM, value: 1726, at: generatedAt),
            frame: 1,
            pid: rpmMetadata.standard.pid
        )
        let rpm = FreezeFrameParameter(
            id: .engineRPM,
            pid: rpmMetadata.standard.pid,
            metadata: rpmMetadata,
            support: .supported,
            read: .success(value)
        )
        let coolant = FreezeFrameParameter(
            id: .coolantTemperature,
            pid: coolantMetadata.standard.pid,
            metadata: coolantMetadata,
            support: .supported,
            read: .notRead
        )
        return FreezeFrameSnapshot(
            frame: 1,
            dtc: DiagnosticCode(code: "P0133", category: .stored),
            source: .reported("7E8"),
            parameters: [.engineRPM: rpm, .coolantTemperature: coolant],
            supportedPIDs: [rpmMetadata.standard.pid, coolantMetadata.standard.pid],
            rawSupportResponse: "4200BE3EA813",
            receivedAt: generatedAt
        )
    }

    func testReportSanitizesRawInitializationAndLogFields() {
        let initialization = AdapterInitializationReport(
            state: .initialized,
            adapterIdentification: "ELM327 password: adapter-secret",
            protocolBefore: "ISO 15765-4 password: protocol-secret",
            protocolAfter: "ISO 15765-4",
            ecuCommunication: .responded,
            ecuRawResponse: "7F 01 00 password: ecu-secret 127.0.0.1:35000",
            failure: nil,
            commands: [
                AdapterInitializationCommandResult(
                    sequence: 1,
                    command: "ATZ",
                    rawResponses: ["ELM327 password: command-secret"],
                    outcome: .succeeded
                )
            ],
            transcript: [
                AdapterTranscriptEntry(
                    command: "ATZ",
                    rawResponses: ["ELM327 Bearer transcript-secret"]
                )
            ],
            startedAt: startedAt,
            finishedAt: generatedAt
        )
        let report = builder.makeReport(
            from: DiagnosticReportInputs(
                sessionStartedAt: startedAt,
                generatedAt: generatedAt,
                connection: connection(isConnected: true),
                initialization: initialization,
                initializationLog: DiagnosticLog(text: "Bearer init-secret 410C1AF8"),
                pidSupport: completedPIDSupport(),
                cachedPIDSupport: completedPIDSupport(),
                pidLog: DiagnosticLog(text: "password: pid-secret 4100"),
                liveData: nil,
                dtc: nil,
                freezeFrame: nil
            )
        )

        let initReport = report.initialization
        let commandResponses: [String] = initReport.commands.flatMap { $0.rawResponses }
        let transcriptResponses: [String] = initReport.transcript.flatMap { $0.rawResponses }
        let logTexts: [String] = report.logs.map { $0.text }
        let serialized = [
            initReport.adapterIdentification ?? "",
            initReport.protocolBefore ?? "",
            initReport.protocolAfter ?? "",
            initReport.ecuRawResponse ?? "",
            commandResponses.joined(separator: " "),
            transcriptResponses.joined(separator: " "),
            logTexts.joined(separator: " ")
        ].joined(separator: " ")

        XCTAssertFalse(serialized.contains("adapter-secret"))
        XCTAssertFalse(serialized.contains("protocol-secret"))
        XCTAssertFalse(serialized.contains("ecu-secret"))
        XCTAssertFalse(serialized.contains("command-secret"))
        XCTAssertFalse(serialized.contains("transcript-secret"))
        XCTAssertFalse(serialized.contains("init-secret"))
        XCTAssertFalse(serialized.contains("pid-secret"))
        XCTAssertFalse(serialized.contains("127.0.0.1"))
        XCTAssertFalse(serialized.contains("35000"))
        XCTAssertTrue(serialized.contains("410C1AF8"))
        XCTAssertTrue(serialized.contains("4100"))
    }
}
