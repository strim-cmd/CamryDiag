import Foundation

struct DiagnosticCode: Identifiable, Equatable, Sendable {
    let id: UUID
    let code: String
    let description: String
    let rawValue: UInt16
    let category: DTCCategory
    let source: DTCSource
    let service: DTCService

    init(
        id: UUID = UUID(),
        code: String,
        description: String = "",
        rawValue: UInt16? = nil,
        category: DTCCategory = .stored,
        source: DTCSource = .unknown(headersDisabled: true),
        service: DTCService = .stored
    ) {
        self.id = id
        self.code = code
        self.description = description
        self.rawValue = rawValue ?? Self.rawValue(from: code)
        self.category = category
        self.source = source
        self.service = service
    }

    private static func rawValue(from code: String) -> UInt16 {
        let upper = code.uppercased()
        guard upper.count == 5 else { return 0 }
        let prefix: UInt16
        switch upper.first {
        case "P": prefix = 0
        case "C": prefix = 1
        case "B": prefix = 2
        case "U": prefix = 3
        default: return 0
        }
        let digits = upper.dropFirst()
        guard let numeric = UInt16(digits, radix: 16), numeric <= 0x3FFF else { return 0 }
        return (prefix << 14) | numeric
    }
}

struct LiveDataSnapshot: Equatable, Sendable {
    let rpm: Int?
    let coolant: Int?
    let speed: Int?
    let parameters: [OBDParameterID: PIDParameterReading]

    init(
        rpm: Int?,
        coolant: Int?,
        speed: Int?,
        parameters: [OBDParameterID: PIDParameterReading] = [:]
    ) {
        self.rpm = rpm
        self.coolant = coolant
        self.speed = speed
        self.parameters = parameters
    }
}

enum DTCReadState: Equatable, Sendable {
    case notRead
    case reading
    case success([DiagnosticCode])
    case empty
    case unavailable(String)
    case failed(DiagnosticFailure)

    var codes: [DiagnosticCode] {
        guard case .success(let codes) = self else { return [] }
        return codes
    }
}

enum DiagnosticFailure: LocalizedError, Equatable, Sendable {
    case invalidEndpoint
    case notConnected
    case busy
    case adapter(String)
    case transport(String)
    case invalidResponse(String)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .invalidEndpoint: return "Проверьте IP-адрес и порт адаптера."
        case .notConnected: return "Нет подключения к адаптеру."
        case .busy: return "Операция уже выполняется или очередь команд заполнена."
        case .adapter(let message): return "Ошибка адаптера: \(message)"
        case .transport(let message): return "Ошибка соединения: \(message)"
        case .invalidResponse(let message): return "Некорректный ответ: \(message)"
        case .cancelled: return "Операция отменена."
        }
    }
}
