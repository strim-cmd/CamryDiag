import Foundation

enum VehicleProfileSource: String, CaseIterable, Codable, Equatable, Sendable {
    case userConfirmed
    case adapterRead
    case imported
}

enum VehicleProfileValidationError: Error, Equatable, Sendable, LocalizedError {
    case emptyDisplayName
    case emptyMake
    case emptyModel
    case emptyGeneration
    case emptyEngineCode
    case emptyMarket
    case emptyTrim
    case invalidVIN
    case modelYearOutOfRange(Int)
    case invalidDisplacement(Double)

    var description: String {
        switch self {
        case .emptyDisplayName:
            return "Название профиля не должно быть пустым."
        case .emptyMake:
            return "Марка автомобиля не должна быть пустой."
        case .emptyModel:
            return "Модель автомобиля не должна быть пустой."
        case .emptyGeneration:
            return "Поколение автомобиля не должно быть пустым."
        case .emptyEngineCode:
            return "Код двигателя не должен быть пустым."
        case .emptyMarket:
            return "Рынок должен быть указан как nil или непустая строка."
        case .emptyTrim:
            return "Комплектация должна быть указана как nil или непустая строка."
        case .invalidVIN:
            return "VIN должен содержать ровно 17 ASCII-символов без I, O и Q."
        case .modelYearOutOfRange:
            return "Год модели вне допустимого диапазона \(VehicleProfile.modelYearRange.lowerBound)–\(VehicleProfile.modelYearRange.upperBound)."
        case .invalidDisplacement:
            return "Объём двигателя должен быть положительным конечным числом."
        }
    }

    var errorDescription: String? { description }
}

struct VehicleProfile: Codable, Equatable, Sendable {
    static let modelYearRange: ClosedRange<Int> = 1900...2100

    let displayName: String
    let make: String
    let model: String
    let generation: String
    let modelYear: Int
    let engineCode: String
    let displacementLiters: Double
    let market: String?
    let trim: String?
    let vin: String?
    let source: VehicleProfileSource
    let updatedAt: Date

    init(
        displayName: String,
        make: String,
        model: String,
        generation: String,
        modelYear: Int,
        engineCode: String,
        displacementLiters: Double,
        market: String? = nil,
        trim: String? = nil,
        vin: String? = nil,
        source: VehicleProfileSource,
        updatedAt: Date
    ) {
        self.displayName = displayName
        self.make = make
        self.model = model
        self.generation = generation
        self.modelYear = modelYear
        self.engineCode = engineCode
        self.displacementLiters = displacementLiters
        self.market = market
        self.trim = trim
        self.vin = vin
        self.source = source
        self.updatedAt = updatedAt
    }

    func validate() throws {
        try Self.requireNonEmpty(displayName, error: .emptyDisplayName)
        try Self.requireNonEmpty(make, error: .emptyMake)
        try Self.requireNonEmpty(model, error: .emptyModel)
        try Self.requireNonEmpty(generation, error: .emptyGeneration)
        try Self.requireNonEmpty(engineCode, error: .emptyEngineCode)

        if let market {
            try Self.requireNonEmpty(market, error: .emptyMarket)
        }
        if let trim {
            try Self.requireNonEmpty(trim, error: .emptyTrim)
        }
        if let vin, !Self.isValidVIN(vin) {
            throw VehicleProfileValidationError.invalidVIN
        }

        guard Self.modelYearRange.contains(modelYear) else {
            throw VehicleProfileValidationError.modelYearOutOfRange(modelYear)
        }
        guard displacementLiters.isFinite, displacementLiters > 0 else {
            throw VehicleProfileValidationError.invalidDisplacement(displacementLiters)
        }
    }

    private static let allowedVINCharacters = CharacterSet(
        charactersIn: "0123456789ABCDEFGHJKLMNPRSTUVWXYZ"
    )

    private static func requireNonEmpty(
        _ value: String,
        error: VehicleProfileValidationError
    ) throws {
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw error
        }
    }

    private static func isValidVIN(_ value: String) -> Bool {
        let scalars = value.unicodeScalars
        guard scalars.count == 17 else { return false }
        return scalars.allSatisfy { scalar in
            scalar.value <= 0x7F && allowedVINCharacters.contains(scalar)
        }
    }
}
