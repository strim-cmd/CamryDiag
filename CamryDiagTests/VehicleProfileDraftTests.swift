import Foundation
import XCTest
@testable import CamryDiag

final class VehicleProfileDraftTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    func testEmptyDraftHasEmptyFields() {
        let draft = VehicleProfileDraft()

        XCTAssertEqual(draft.displayName, "")
        XCTAssertEqual(draft.make, "")
        XCTAssertEqual(draft.model, "")
        XCTAssertEqual(draft.generation, "")
        XCTAssertEqual(draft.modelYearText, "")
        XCTAssertEqual(draft.engineCode, "")
        XCTAssertEqual(draft.displacementText, "")
        XCTAssertEqual(draft.market, "")
        XCTAssertEqual(draft.trim, "")
        XCTAssertEqual(draft.vin, "")
    }

    func testDraftInitializedFromProfileCopiesFields() {
        let profile = makeProfile()

        let draft = VehicleProfileDraft(profile: profile)

        XCTAssertEqual(draft.displayName, profile.displayName)
        XCTAssertEqual(draft.make, profile.make)
        XCTAssertEqual(draft.model, profile.model)
        XCTAssertEqual(draft.generation, profile.generation)
        XCTAssertEqual(draft.modelYearText, "2013")
        XCTAssertEqual(draft.engineCode, profile.engineCode)
        XCTAssertEqual(draft.displacementText, "2.5")
        XCTAssertEqual(draft.market, "Россия")
        XCTAssertEqual(draft.trim, "Comfort")
        XCTAssertEqual(draft.vin, "1HGCM82633A004352")
    }

    func testNilOptionalFieldsInitializeAsEmptyStrings() {
        let profile = makeProfile(market: nil, trim: nil, vin: nil)

        let draft = VehicleProfileDraft(profile: profile)

        XCTAssertEqual(draft.market, "")
        XCTAssertEqual(draft.trim, "")
        XCTAssertEqual(draft.vin, "")
    }

    func testRequiredFieldsAreTrimmedWhenBuildingProfile() throws {
        var draft = makeValidDraft()
        draft.displayName = "  Toyota Camry XV50 \n"
        draft.make = " Toyota "
        draft.model = "\tCamry "
        draft.generation = " XV50\n"
        draft.engineCode = " 1AZ-FE "

        let profile = try draft.makeProfile(updatedAt: fixedDate)

        XCTAssertEqual(profile.displayName, "Toyota Camry XV50")
        XCTAssertEqual(profile.make, "Toyota")
        XCTAssertEqual(profile.model, "Camry")
        XCTAssertEqual(profile.generation, "XV50")
        XCTAssertEqual(profile.engineCode, "1AZ-FE")
    }

    func testEmptyRequiredFieldsMapToTheirFields() {
        let cases: [(VehicleProfileDraftField, VehicleProfileValidationError, (inout VehicleProfileDraft) -> Void)] = [
            (.displayName, .emptyDisplayName, { $0.displayName = " \n" }),
            (.make, .emptyMake, { $0.make = "" }),
            (.model, .emptyModel, { $0.model = "\t" }),
            (.generation, .emptyGeneration, { $0.generation = "  " }),
            (.engineCode, .emptyEngineCode, { $0.engineCode = "\n" })
        ]

        for (field, domainError, mutate) in cases {
            var draft = makeValidDraft()
            mutate(&draft)

            assertDraftError(
                draft,
                equals: .validation(field: field, error: domainError)
            )
        }
    }

    func testEmptyOptionalFieldsBecomeNil() throws {
        var draft = makeValidDraft()
        draft.market = "  "
        draft.trim = "\n"

        let profile = try draft.makeProfile(updatedAt: fixedDate)

        XCTAssertNil(profile.market)
        XCTAssertNil(profile.trim)
    }

    func testOptionalFieldsAreTrimmed() throws {
        var draft = makeValidDraft()
        draft.market = " Россия "
        draft.trim = "\tComfort\n"

        let profile = try draft.makeProfile(updatedAt: fixedDate)

        XCTAssertEqual(profile.market, "Россия")
        XCTAssertEqual(profile.trim, "Comfort")
    }

    func testVINHandlesEmptyAndNonASCIIInput() throws {
        var emptyDraft = makeValidDraft()
        emptyDraft.vin = " \n"

        let profile = try emptyDraft.makeProfile(updatedAt: fixedDate)

        XCTAssertNil(profile.vin)

        for vin in [
            "1HGCM82633A00435\u{017F}",
            "1HGCM82633A0043\u{FB05}"
        ] {
            var invalidDraft = makeValidDraft()
            invalidDraft.vin = vin

            assertDraftError(
                invalidDraft,
                equals: .validation(field: .vin, error: .invalidVIN)
            )
        }
    }

    func testValidVINIsNormalizedToUppercase() throws {
        let cases: [(String, String)] = [
            ("1hgcm82633a004352", "1HGCM82633A004352"),
            (" \n1hgcm82633a004352\t ", "1HGCM82633A004352")
        ]

        for (vin, expected) in cases {
            var draft = makeValidDraft()
            draft.vin = vin

            let profile = try draft.makeProfile(updatedAt: fixedDate)

            XCTAssertEqual(profile.vin, expected)
        }
    }

    func testInvalidVINLengthMapsToVINField() {
        for vin in ["1HGCM82633A00435", "1HGCM82633A0043522"] {
            var draft = makeValidDraft()
            draft.vin = vin

            assertDraftError(
                draft,
                equals: .validation(field: .vin, error: .invalidVIN)
            )
        }
    }

    func testInvalidVINCharactersMapToVINField() {
        for vin in [
            "1HGCM82633A00435I",
            "1HGCM82633A00435O",
            "1HGCM82633A00435Q",
            "1HGCM82633A00435-",
            "1HGCM82633A00435Я"
        ] {
            var draft = makeValidDraft()
            draft.vin = vin

            assertDraftError(
                draft,
                equals: .validation(field: .vin, error: .invalidVIN)
            )
        }
    }

    func testValidModelYearAndBoundariesAreAccepted() throws {
        let cases: [(String, Int)] = [
            ("1900", 1900),
            (" 2013 ", 2013),
            ("2100\n", 2100)
        ]

        for (text, expected) in cases {
            var draft = makeValidDraft()
            draft.modelYearText = text

            let profile = try draft.makeProfile(updatedAt: fixedDate)

            XCTAssertEqual(profile.modelYear, expected)
        }
    }

    func testNonNumericModelYearMapsToModelYearField() {
        for yearText in ["", "2013.0", "abc"] {
            var draft = makeValidDraft()
            draft.modelYearText = yearText

            assertDraftError(draft, equals: .invalidModelYear)
        }
    }

    func testOutOfRangeModelYearMapsToModelYearField() {
        for year in [1899, 2101] {
            var draft = makeValidDraft()
            draft.modelYearText = String(year)

            assertDraftError(
                draft,
                equals: .validation(
                    field: .modelYear,
                    error: .modelYearOutOfRange(year)
                )
            )
        }
    }

    func testDisplacementAcceptsDotAndComma() throws {
        let cases: [(String, Double)] = [
            ("2.0", 2.0),
            ("2,5", 2.5),
            (" 2,5 ", 2.5),
            ("2", 2.0),
            ("\t2.0\n", 2.0)
        ]

        for (text, expected) in cases {
            var draft = makeValidDraft()
            draft.displacementText = text

            let profile = try draft.makeProfile(updatedAt: fixedDate)

            XCTAssertEqual(profile.displacementLiters, expected, accuracy: 0.0001)
        }
    }

    func testZeroAndNegativeDisplacementMapToDisplacementField() {
        for value in [0.0, -1.0, -0.1] {
            var draft = makeValidDraft()
            draft.displacementText = String(value)

            assertDraftError(
                draft,
                equals: .validation(
                    field: .displacementLiters,
                    error: .invalidDisplacement(value)
                )
            )
        }
    }

    func testNonFiniteDisplacementIsRejected() {
        let infinityCases: [(String, Double)] = [
            ("inf", Double.infinity),
            ("infinity", Double.infinity),
            ("-inf", -Double.infinity)
        ]

        for (text, value) in infinityCases {
            var draft = makeValidDraft()
            draft.displacementText = text

            assertDraftError(
                draft,
                equals: .validation(
                    field: .displacementLiters,
                    error: .invalidDisplacement(value)
                )
            )
        }

        var nanDraft = makeValidDraft()
        nanDraft.displacementText = "nan"

        XCTAssertThrowsError(try nanDraft.makeProfile(updatedAt: fixedDate)) { error in
            guard let draftError = error as? VehicleProfileDraftError else {
                return XCTFail("Unexpected error type: \(error)")
            }

            XCTAssertEqual(draftError.field, .displacementLiters)
            XCTAssertNotNil(draftError.errorDescription)

            guard case .validation(_, let domainError) = draftError else {
                return XCTFail("Unexpected error: \(draftError)")
            }

            guard case .invalidDisplacement(let value) = domainError else {
                return XCTFail("Unexpected domain error: \(domainError)")
            }

            XCTAssertTrue(value.isNaN)
        }
    }

    func testNonNumericDisplacementMapsToDisplacementField() {
        for text in ["", "abc", "1.2.3"] {
            var draft = makeValidDraft()
            draft.displacementText = text

            assertDraftError(draft, equals: .invalidDisplacement)
        }
    }

    func testCreateUsesUserConfirmedSource() throws {
        let profile = try makeValidDraft().makeProfile(updatedAt: fixedDate)

        XCTAssertEqual(profile.source, .userConfirmed)
    }

    func testEditPreservesSource() throws {
        for source in [VehicleProfileSource.adapterRead, .imported] {
            let draft = VehicleProfileDraft(profile: makeProfile(source: source))

            let profile = try draft.makeProfile(updatedAt: fixedDate)

            XCTAssertEqual(profile.source, source)
        }
    }

    func testUpdatedAtIsPassedThroughDeterministically() throws {
        let profile = try makeValidDraft().makeProfile(updatedAt: fixedDate)

        XCTAssertEqual(profile.updatedAt, fixedDate)
    }

    private func makeValidDraft() -> VehicleProfileDraft {
        var draft = VehicleProfileDraft()
        draft.displayName = "Toyota Camry XV50"
        draft.make = "Toyota"
        draft.model = "Camry"
        draft.generation = "XV50"
        draft.modelYearText = "2013"
        draft.engineCode = "1AZ-FE"
        draft.displacementText = "2.0"
        return draft
    }

    private func makeProfile(
        source: VehicleProfileSource = .userConfirmed,
        market: String? = "Россия",
        trim: String? = "Comfort",
        vin: String? = "1HGCM82633A004352"
    ) -> VehicleProfile {
        VehicleProfile(
            displayName: "Toyota Camry XV50",
            make: "Toyota",
            model: "Camry",
            generation: "XV50",
            modelYear: 2013,
            engineCode: "1AZ-FE",
            displacementLiters: 2.5,
            market: market,
            trim: trim,
            vin: vin,
            source: source,
            updatedAt: fixedDate
        )
    }

    private func assertDraftError(
        _ draft: VehicleProfileDraft,
        equals expected: VehicleProfileDraftError,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(
            try draft.makeProfile(updatedAt: fixedDate),
            file: file,
            line: line
        ) { error in
            guard let draftError = error as? VehicleProfileDraftError else {
                return XCTFail(
                    "Unexpected error type: \(error)",
                    file: file,
                    line: line
                )
            }

            XCTAssertEqual(draftError, expected, file: file, line: line)
            XCTAssertNotNil(draftError.errorDescription, file: file, line: line)
        }
    }
}
