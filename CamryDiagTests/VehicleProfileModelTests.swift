import XCTest
@testable import CamryDiag

final class VehicleProfileModelTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    func testValidProfilePassesValidation() throws {
        let profile = makeProfile(vin: "1HGCM82633A004352")

        try profile.validate()

        XCTAssertEqual(profile.displayName, "Toyota Camry XV50")
        XCTAssertEqual(profile.make, "Toyota")
        XCTAssertEqual(profile.model, "Camry")
        XCTAssertEqual(profile.generation, "XV50")
        XCTAssertEqual(profile.modelYear, 2013)
        XCTAssertEqual(profile.engineCode, "1AZ-FE")
        XCTAssertEqual(profile.displacementLiters, 2.0)
        XCTAssertEqual(profile.vin, "1HGCM82633A004352")
        XCTAssertEqual(profile.source, .userConfirmed)
        XCTAssertEqual(profile.updatedAt, fixedDate)
    }

    func testUnknownOptionalFieldsRemainNil() throws {
        let profile = makeProfile()

        try profile.validate()

        XCTAssertNil(profile.market)
        XCTAssertNil(profile.trim)
        XCTAssertNil(profile.vin)
    }

    func testEmptyRequiredStringFieldsAreRejected() {
        let cases: [(VehicleProfile, VehicleProfileValidationError)] = [
            (makeProfile(displayName: ""), .emptyDisplayName),
            (makeProfile(displayName: " \n"), .emptyDisplayName),
            (makeProfile(make: ""), .emptyMake),
            (makeProfile(model: "  "), .emptyModel),
            (makeProfile(generation: ""), .emptyGeneration),
            (makeProfile(engineCode: "\t"), .emptyEngineCode)
        ]

        for (profile, expectedError) in cases {
            assertValidationError(expectedError, for: profile)
        }
    }

    func testEmptyOptionalStringsAreRejected() {
        assertValidationError(.emptyMarket, for: makeProfile(market: ""))
        assertValidationError(.emptyTrim, for: makeProfile(trim: " \n"))
    }

    func testInvalidVINIsRejected() {
        let invalidVINs = [
            "",
            "1HGCM82633A00435",
            "1HGCM82633A0043522",
            "1HGCM82633A00435I",
            "1HGCM82633A00435O",
            "1HGCM82633A00435Q",
            "1hgcm82633a004352",
            "1HGCM82633A00435-",
            "1HGCM82633A00435Я"
        ]

        for vin in invalidVINs {
            assertValidationError(.invalidVIN, for: makeProfile(vin: vin))
        }
    }

    func testValidVINIsAccepted() throws {
        let profile = makeProfile(vin: "1HGCM82633A004352")

        try profile.validate()

        XCTAssertEqual(profile.vin, "1HGCM82633A004352")
    }

    func testInvalidModelYearIsRejected() {
        for year in [1899, 2101] {
            assertValidationError(
                .modelYearOutOfRange(year),
                for: makeProfile(modelYear: year)
            )
        }
    }

    func testModelYearBoundariesAreAccepted() throws {
        for year in [VehicleProfile.modelYearRange.lowerBound, VehicleProfile.modelYearRange.upperBound] {
            try makeProfile(modelYear: year).validate()
        }
    }

    func testInvalidDisplacementIsRejected() {
        for value in [0, -1.0, Double.infinity, -Double.infinity, Double.nan] {
            XCTAssertThrowsError(try makeProfile(displacementLiters: value).validate()) { error in
                guard let validationError = error as? VehicleProfileValidationError else {
                    return XCTFail("Unexpected error type: \(error)")
                }

                guard case .invalidDisplacement = validationError else {
                    return XCTFail("Expected invalidDisplacement, got \(validationError)")
                }
            }
        }
    }

    private func makeProfile(
        displayName: String = "Toyota Camry XV50",
        make: String = "Toyota",
        model: String = "Camry",
        generation: String = "XV50",
        modelYear: Int = 2013,
        engineCode: String = "1AZ-FE",
        displacementLiters: Double = 2.0,
        market: String? = nil,
        trim: String? = nil,
        vin: String? = nil,
        source: VehicleProfileSource = .userConfirmed
    ) -> VehicleProfile {
        VehicleProfile(
            displayName: displayName,
            make: make,
            model: model,
            generation: generation,
            modelYear: modelYear,
            engineCode: engineCode,
            displacementLiters: displacementLiters,
            market: market,
            trim: trim,
            vin: vin,
            source: source,
            updatedAt: fixedDate
        )
    }

    private func assertValidationError(
        _ expectedError: VehicleProfileValidationError,
        for profile: VehicleProfile,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(try profile.validate(), file: file, line: line) { error in
            guard let validationError = error as? VehicleProfileValidationError else {
                return XCTFail("Unexpected error type: \(error)", file: file, line: line)
            }

            XCTAssertEqual(validationError, expectedError, file: file, line: line)
        }
    }
}
