import Foundation
import XCTest
@testable import CamryDiag

final class DiagnosticReportFormatterTests: XCTestCase {
    private let metadata = OBDMetadataCatalog.metadata(for: .engineRPM)!

    func testLiveValueTextPreservesActualValue() {
        let reading = PIDParameterReading(
            id: .engineRPM,
            metadata: metadata,
            support: .supported,
            read: .value(decoded(value: 1726))
        )

        XCTAssertEqual(DiagnosticReportFormatter.liveValueText(for: reading), "1726")
    }

    func testLiveValueTextReturnsPlaceholderForNilValue() {
        let reading = PIDParameterReading(
            id: .engineRPM,
            metadata: metadata,
            support: .supported,
            read: .notRequested
        )

        XCTAssertEqual(DiagnosticReportFormatter.liveValueText(for: reading), "—")
    }

    func testLiveValueTextReturnsPlaceholderForUnavailable() {
        let reading = PIDParameterReading(
            id: .engineRPM,
            metadata: metadata,
            support: .supported,
            read: .unavailable("нет ответа")
        )

        XCTAssertEqual(DiagnosticReportFormatter.liveValueText(for: reading), "Н/Д")
    }

    func testLiveValueTextReturnsPlaceholderForFailedRead() {
        let reading = PIDParameterReading(
            id: .engineRPM,
            metadata: metadata,
            support: .supported,
            read: .readError("ошибка чтения")
        )

        XCTAssertEqual(DiagnosticReportFormatter.liveValueText(for: reading), "Ошибка")
    }

    func testLiveUnitTextPreservesUnitForActualValue() {
        let reading = PIDParameterReading(
            id: .engineRPM,
            metadata: metadata,
            support: .supported,
            read: .value(decoded(value: 1726))
        )

        XCTAssertEqual(DiagnosticReportFormatter.liveUnitText(for: reading), "об/мин")
    }

    func testLiveUnitTextSuppressesUnitForNilValue() {
        let reading = PIDParameterReading(
            id: .engineRPM,
            metadata: metadata,
            support: .supported,
            read: .notRequested
        )

        XCTAssertEqual(DiagnosticReportFormatter.liveUnitText(for: reading), "")
    }

    func testLiveUnitTextSuppressesUnitForUnavailable() {
        let reading = PIDParameterReading(
            id: .engineRPM,
            metadata: metadata,
            support: .supported,
            read: .unavailable("нет ответа")
        )

        XCTAssertEqual(DiagnosticReportFormatter.liveUnitText(for: reading), "")
    }

    func testLiveUnitTextSuppressesUnitForFailedRead() {
        let reading = PIDParameterReading(
            id: .engineRPM,
            metadata: metadata,
            support: .supported,
            read: .readError("ошибка чтения")
        )

        XCTAssertEqual(DiagnosticReportFormatter.liveUnitText(for: reading), "")
    }

    func testValueTextSuppressesUnitWhenValueMissing() {
        XCTAssertEqual(DiagnosticReportFormatter.valueText(nil, unit: "об/мин"), "—")
    }

    private func decoded(value: Double) -> OBDDecodedValue {
        OBDDecodedValue(
            id: .engineRPM,
            value: value,
            unit: "об/мин",
            rawResponse: "410C0C64",
            rawBytes: [],
            decoderID: "test.decoder",
            decodedAt: Date()
        )
    }
}
