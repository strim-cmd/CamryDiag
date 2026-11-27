import Foundation

struct DiagnosticCode: Identifiable, Equatable, Sendable {
    let id: UUID
    let code: String
    let description: String

    init(id: UUID = UUID(), code: String, description: String = "") {
        self.id = id
        self.code = code
        self.description = description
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
    case empty
    case codes([DiagnosticCode])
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
