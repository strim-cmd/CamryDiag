import XCTest
@testable import CamryDiag

final class PIDMetadataTests: XCTestCase {
    func testEveryImplementedPIDHasMetadata() {
        XCTAssertEqual(OBDParameterID.allCases.count, 3)

        for id in OBDParameterID.allCases {
            XCTAssertNotNil(OBDMetadataCatalog.metadata(for: id), "missing metadata for \(id.rawValue)")
        }
        XCTAssertEqual(OBDMetadataCatalog.implemented.count, OBDParameterID.allCases.count)
    }

    func testPIDAndModeMatchCommand() {
        for metadata in OBDMetadataCatalog.all {
            let expectedCommand = String(format: "01%02X", metadata.standard.pid)
            XCTAssertEqual(metadata.standard.service, 0x01)
            XCTAssertEqual(metadata.technical.command, expectedCommand)
            XCTAssertEqual(
                OBDMetadataCatalog.metadata(service: metadata.standard.service, pid: metadata.standard.pid),
                metadata
            )
        }
    }

    func testUnitsAreStandard() {
        XCTAssertEqual(OBDMetadataCatalog.metadata(for: .engineRPM)?.standard.unit, "rpm")
        XCTAssertEqual(OBDMetadataCatalog.metadata(for: .coolantTemperature)?.standard.unit, "°C")
        XCTAssertEqual(OBDMetadataCatalog.metadata(for: .vehicleSpeed)?.standard.unit, "km/h")
    }

    func testFormulasMatchStandardDefinitions() {
        XCTAssertEqual(
            OBDMetadataCatalog.metadata(for: .engineRPM)?.standard.formula,
            "((A * 256) + B) / 4"
        )
        XCTAssertEqual(
            OBDMetadataCatalog.metadata(for: .coolantTemperature)?.standard.formula,
            "A - 40"
        )
        XCTAssertEqual(
            OBDMetadataCatalog.metadata(for: .vehicleSpeed)?.standard.formula,
            "A"
        )
    }

    func testPayloadLengthsAndRangesAreStandard() {
        XCTAssertEqual(OBDMetadataCatalog.metadata(for: .engineRPM)?.standard.payloadByteCount, 2)
        XCTAssertEqual(OBDMetadataCatalog.metadata(for: .engineRPM)?.standard.maximum, 16_383.75)
        XCTAssertEqual(OBDMetadataCatalog.metadata(for: .coolantTemperature)?.standard.minimum, -40)
        XCTAssertEqual(OBDMetadataCatalog.metadata(for: .coolantTemperature)?.standard.maximum, 215)
        XCTAssertEqual(OBDMetadataCatalog.metadata(for: .vehicleSpeed)?.standard.maximum, 255)
    }

    func testMetadataLayersAreSeparate() {
        let metadata = OBDMetadataCatalog.metadata(for: .engineRPM)!

        XCTAssertEqual(metadata.technical.identifier, "obd.mode01.pid0C")
        XCTAssertEqual(metadata.standard.specification, "SAE J1979 / ISO 15031-5 Appendix B")
        XCTAssertEqual(metadata.presentation.displayName, "Обороты")
        XCTAssertEqual(metadata.presentation.technicalName, "Engine speed")
        XCTAssertTrue(metadata.isFullyImplemented)
    }
}
