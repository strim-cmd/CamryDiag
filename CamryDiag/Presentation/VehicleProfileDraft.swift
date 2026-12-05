import Foundation

enum VehicleProfileDraftField: String, CaseIterable, Hashable, Sendable {
    case displayName
    case make
    case model
    case generation
    case modelYear
    case engineCode
    case displacementLiters
    case market
    case trim
    case vin
}

enum VehicleProfileDraftError: Error, Equatable, Sendable, LocalizedError {
    case invalidModelYear
    case invalidDisplacement
    case validation(field: VehicleProfileDraftField, error: VehicleProfileValidationError)

    var field: VehicleProfileDraftField {
        switch self {
        case .invalidModelYear:
            return .modelYear
        case .invalidDisplacement:
            return .displacementLiters
        case .validation(let field, _):
            return field
        }
    }

    var domainError: VehicleProfileValidationError? {
        guard case .validation(_, let error) = self else {
            return nil
        }
        return error
    }

    var errorDescription: String? {
        switch self {
        case .invalidModelYear:
            return "Год модели должен быть целым числом."
        case .invalidDisplacement:
            return "Объём двигателя должен быть числом."
        case .validation(_, let error):
            return error.errorDescription
        }
    }
}

struct VehicleProfileDraft: Equatable, Sendable {
    var displayName: String
    var make: String
    var model: String
    var generation: String
    var modelYearText: String
    var engineCode: String
    var displacementText: String
    var market: String
    var trim: String
    var vin: String

    private let source: VehicleProfileSource

    init() {
        self.displayName = ""
        self.make = ""
        self.model = ""
        self.generation = ""
        self.modelYearText = ""
        self.engineCode = ""
        self.displacementText = ""
        self.market = ""
        self.trim = ""
        self.vin = ""
        self.source = .userConfirmed
    }

    init(profile: VehicleProfile) {
        self.displayName = profile.displayName
        self.make = profile.make
        self.model = profile.model
        self.generation = profile.generation
        self.modelYearText = String(profile.modelYear)
        self.engineCode = profile.engineCode
        self.displacementText = Self.displacementText(for: profile.displacementLiters)
        self.market = profile.market ?? ""
        self.trim = profile.trim ?? ""
        self.vin = profile.vin ?? ""
        self.source = profile.source
    }

    /// Returns the first validation error encountered.
    ///
    /// Year and displacement parse errors are reported before the Domain
    /// validation, which remains fail-fast.
    func makeProfile(
        updatedAt: Date,
        sourceOverride: VehicleProfileSource? = nil
    ) throws -> VehicleProfile {
        let profile = VehicleProfile(
            displayName: Self.trimmed(displayName),
            make: Self.trimmed(make),
            model: Self.trimmed(model),
            generation: Self.trimmed(generation),
            modelYear: try modelYear(),
            engineCode: Self.trimmed(engineCode),
            displacementLiters: try displacementLiters(),
            market: Self.optionalValue(market),
            trim: Self.optionalValue(trim),
            vin: try Self.optionalVIN(vin),
            source: sourceOverride ?? source,
            updatedAt: updatedAt
        )

        do {
            try profile.validate()
        } catch let error as VehicleProfileValidationError {
            throw VehicleProfileDraftError.validation(
                field: Self.field(for: error),
                error: error
            )
        }

        return profile
    }

    private func modelYear() throws -> Int {
        guard let value = Int(Self.trimmed(modelYearText)) else {
            throw VehicleProfileDraftError.invalidModelYear
        }
        return value
    }

    private func displacementLiters() throws -> Double {
        let normalized = Self.trimmed(displacementText)
            .replacingOccurrences(of: ",", with: ".")

        guard let value = Double(normalized) else {
            throw VehicleProfileDraftError.invalidDisplacement
        }
        return value
    }

    private static func trimmed(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func optionalValue(_ value: String) -> String? {
        let value = trimmed(value)
        return value.isEmpty ? nil : value
    }

    private static func optionalVIN(_ value: String) throws -> String? {
        let value = trimmed(value)
        guard !value.isEmpty else { return nil }
        guard value.unicodeScalars.allSatisfy({ $0.value <= 0x7F }) else {
            throw VehicleProfileDraftError.validation(
                field: .vin,
                error: .invalidVIN
            )
        }
        return value.uppercased()
    }

    private static func displacementText(for value: Double) -> String {
        String(value)
    }

    private static func field(
        for error: VehicleProfileValidationError
    ) -> VehicleProfileDraftField {
        switch error {
        case .emptyDisplayName:
            return .displayName
        case .emptyMake:
            return .make
        case .emptyModel:
            return .model
        case .emptyGeneration:
            return .generation
        case .emptyEngineCode:
            return .engineCode
        case .emptyMarket:
            return .market
        case .emptyTrim:
            return .trim
        case .invalidVIN:
            return .vin
        case .modelYearOutOfRange:
            return .modelYear
        case .invalidDisplacement:
            return .displacementLiters
        }
    }
}
