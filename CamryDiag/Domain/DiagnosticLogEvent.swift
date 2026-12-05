import Foundation

enum DiagnosticLogSchema {
    static let currentVersion = 1
}

enum DiagnosticLogCategory: String, Codable, CaseIterable, Equatable, Sendable {
    case connection
    case elm327
    case obd
    case application
    case storage
    case export
    case ui
}

enum DiagnosticLogSeverity: String, Codable, CaseIterable, Equatable, Sendable {
    case debug
    case info
    case warning
    case error
}

enum DiagnosticLogErrorClass: String, Codable, CaseIterable, Equatable, Sendable {
    case none
    case transport
    case timeout
    case adapter
    case protocolError
    case parser
    case storage
    case cancellation
    case unknown
}

struct DiagnosticLogEvent: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let timestamp: Date
    let schemaVersion: Int
    let category: DiagnosticLogCategory
    let severity: DiagnosticLogSeverity
    let name: String
    let sessionIdentifier: String?
    let operationIdentifier: String?
    let commandIdentifier: String?
    let message: String
    let metadata: [String: String]
    let rawRequest: String?
    let rawResponse: String?
    let errorClass: DiagnosticLogErrorClass?

    private enum CodingKeys: String, CodingKey {
        case id
        case timestamp
        case schemaVersion
        case category
        case severity
        case name
        case sessionIdentifier
        case operationIdentifier
        case commandIdentifier
        case message
        case metadata
        case rawRequest
        case rawResponse
        case errorClass
    }

    init(
        id: String = UUID().uuidString,
        timestamp: Date = Date(),
        schemaVersion: Int = DiagnosticLogSchema.currentVersion,
        category: DiagnosticLogCategory,
        severity: DiagnosticLogSeverity,
        name: String,
        sessionIdentifier: String? = nil,
        operationIdentifier: String? = nil,
        commandIdentifier: String? = nil,
        message: String,
        metadata: [String: String] = [:],
        rawRequest: String? = nil,
        rawResponse: String? = nil,
        errorClass: DiagnosticLogErrorClass? = nil
    ) {
        self.id = DiagnosticLogSanitizer.identifier(id)
        self.timestamp = timestamp
        self.schemaVersion = schemaVersion
        self.category = category
        self.severity = severity
        self.name = DiagnosticLogSanitizer.identifier(name)
        self.sessionIdentifier = sessionIdentifier.map(DiagnosticLogSanitizer.identifier)
        self.operationIdentifier = operationIdentifier.map(DiagnosticLogSanitizer.identifier)
        self.commandIdentifier = commandIdentifier.map(DiagnosticLogSanitizer.identifier)
        self.message = DiagnosticLogSanitizer.message(message)
        self.metadata = DiagnosticLogSanitizer.metadata(metadata)
        self.rawRequest = rawRequest.map(DiagnosticLogSanitizer.rawPayload)
        self.rawResponse = rawResponse.map(DiagnosticLogSanitizer.rawPayload)
        self.errorClass = errorClass
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(String.self, forKey: .id)
        let timestamp = try container.decode(Date.self, forKey: .timestamp)
        let schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        let category = try container.decode(DiagnosticLogCategory.self, forKey: .category)
        let severity = try container.decode(DiagnosticLogSeverity.self, forKey: .severity)
        let name = try container.decode(String.self, forKey: .name)
        let sessionIdentifier = try container.decodeIfPresent(String.self, forKey: .sessionIdentifier)
        let operationIdentifier = try container.decodeIfPresent(String.self, forKey: .operationIdentifier)
        let commandIdentifier = try container.decodeIfPresent(String.self, forKey: .commandIdentifier)
        let message = try container.decode(String.self, forKey: .message)
        let metadata = try container.decode([String: String].self, forKey: .metadata)
        let rawRequest = try container.decodeIfPresent(String.self, forKey: .rawRequest)
        let rawResponse = try container.decodeIfPresent(String.self, forKey: .rawResponse)
        let errorClass = try container.decodeIfPresent(DiagnosticLogErrorClass.self, forKey: .errorClass)

        self.init(
            id: id,
            timestamp: timestamp,
            schemaVersion: schemaVersion,
            category: category,
            severity: severity,
            name: name,
            sessionIdentifier: sessionIdentifier,
            operationIdentifier: operationIdentifier,
            commandIdentifier: commandIdentifier,
            message: message,
            metadata: metadata,
            rawRequest: rawRequest,
            rawResponse: rawResponse,
            errorClass: errorClass
        )
    }
}

enum DiagnosticLogCoding {
    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(makeFormatter().string(from: date))
        }
        return encoder
    }

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            guard let date = makeFormatter().date(from: text) else {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Invalid ISO8601 timestamp"
                )
            }
            return date
        }
        return decoder
    }

    static func encodeLine(_ event: DiagnosticLogEvent) throws -> String {
        let data = try encoder.encode(event)
        guard let line = String(data: data, encoding: .utf8) else {
            throw EncodingError.invalidValue(
                event,
                .init(codingPath: [], debugDescription: "Encoded log line is not UTF-8")
            )
        }
        return line
    }

    static func decode(line: String) throws -> DiagnosticLogEvent {
        try decoder.decode(DiagnosticLogEvent.self, from: Data(line.utf8))
    }

    private static func makeFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        formatter.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return formatter
    }
}

enum DiagnosticLogLimits {
    static let maxIdentifierLength = 128
    static let maxMessageLength = 2048
    static let maxMetadataEntries = 64
    static let maxMetadataKeyLength = 128
    static let maxMetadataValueLength = 512
    static let maxRawPayloadLength = 4096
}

enum DiagnosticLogSanitizer {
    static func text(_ value: String) -> String {
        message(value)
    }

    static func errorDescription(_ error: Error) -> String {
        text(error.localizedDescription)
    }

    static func message(_ value: String) -> String {
        sanitize(value, limit: DiagnosticLogLimits.maxMessageLength)
    }

    static func rawPayload(_ value: String) -> String {
        sanitize(value, limit: DiagnosticLogLimits.maxRawPayloadLength)
    }

    static func identifier(_ value: String) -> String {
        sanitize(value, limit: DiagnosticLogLimits.maxIdentifierLength)
    }

    static func metadata(_ value: [String: String]) -> [String: String] {
        var result: [String: String] = [:]
        for key in value.keys.sorted().prefix(DiagnosticLogLimits.maxMetadataEntries) {
            let sanitizedKey = sanitize(key, limit: DiagnosticLogLimits.maxMetadataKeyLength)
            let rawValue = value[key] ?? ""
            let sanitizedValue = isSecretMetadataKey(sanitizedKey)
                ? bound("[redacted-secret]", limit: DiagnosticLogLimits.maxMetadataValueLength)
                : sanitize(rawValue, limit: DiagnosticLogLimits.maxMetadataValueLength)
            result[sanitizedKey] = sanitizedValue
        }
        return result
    }

    private static func isSecretMetadataKey(_ key: String) -> Bool {
        let pattern = #"(?i)(password|passwd|pwd|token|secret|api[_-]?key|credentials?|auth|authorization|ssid|wifi[_-]?ssid|network|пароль|секрет|токен|ключ|сеть|вайфай)"#
        return key.range(of: pattern, options: .regularExpression) != nil
    }

    private static func sanitize(_ value: String, limit: Int) -> String {
        let normalized = value
            .replacingOccurrences(of: "\\\"", with: "\"")
            .replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\r", with: "\r")
        return bound(redactEndpoints(redactSecrets(normalized)), limit: limit)
    }

    private static func redactSecrets(_ value: String) -> String {
        let keyword = #"(?:password|passwd|pwd|token|secret|api[_-]?key|credentials?|auth|authorization|ssid|wifi[_-]?ssid|network|пароль|секрет|токен|ключ|сеть|вайфай)"#
        let secretValue = #"(?:"(?:\\.|[^"])*"|'(?:\\.|[^'])*'|[^\s,;|]+)"#
        var result = replace(
            pattern: #"(?i)\b(Basic|Bearer)\s+[A-Za-z0-9._~%+/=-]+"#,
            in: value,
            template: "$1 [redacted-secret]"
        )
        result = replace(
            pattern: #"(?i)\b([a-z][a-z0-9+.-]*://)([^:/@\s]+):([^@\s]+)@"#,
            in: result,
            template: "$1[redacted-secret]@"
        )
        result = replace(
            pattern: #"(?<![\p{L}\p{N}])//[^:/@\s]+:[^@\s]+@"#,
            in: result,
            template: "//[redacted-secret]@"
        )
        result = replace(
            pattern: "(?i)(?<!\\p{L})(\(keyword))(?!\\p{L})\\s*[:=]\\s*\(secretValue)",
            in: result,
            template: "$1=[redacted-secret]"
        )
        result = replace(
            pattern: "(?i)(?<!\\p{L})\"(\(keyword))\"\\s*[:]\\s*\(secretValue)",
            in: result,
            template: "\"$1\": \"[redacted-secret]\""
        )
        result = replace(
            pattern: "(?i)(?<!\\p{L})(ssid|wifi[_-]?ssid|сеть|вайфай)(?!\\p{L})\\s+\(secretValue)",
            in: result,
            template: "$1 [redacted-secret]"
        )
        return result
    }

    private static func redactEndpoints(_ value: String) -> String {
        var result = value
        result = replace(
            pattern: #"(?<![\d.])(?:\d{1,3})(?:\.(?:\d{1,3})){3}(?::\d{1,5})?(?!\d)"#,
            in: result,
            template: "[redacted-endpoint]",
            fallback: "[redacted-endpoint]"
        )
        result = replace(
            pattern: #"(?<![\w.-])\[[0-9A-Fa-f]{0,4}(?::[0-9A-Fa-f]{0,4}){2,7}(?:%[A-Za-z0-9._-]+)?\](?::\d{1,5})?(?![\w.-])"#,
            in: result,
            template: "[redacted-endpoint]",
            fallback: "[redacted-endpoint]"
        )
        result = replace(
            pattern: #"(?<![:0-9A-Fa-f])(?:[0-9A-Fa-f]{0,4}:){2,7}[0-9A-Fa-f]{0,4}(?:%[A-Za-z0-9._-]+)?(?::\d{1,5})?(?![:0-9A-Fa-f])"#,
            in: result,
            template: "[redacted-endpoint]",
            fallback: "[redacted-endpoint]"
        )
        result = replace(
            pattern: #"(?<![\p{L}\p{N}.-])(?:localhost|(?:[\p{L}\p{N}](?:[\p{L}\p{N}-]{0,61}[\p{L}\p{N}])?\.)+[\p{L}]{2,63}):\d{1,5}(?![\p{L}\p{N}])"#,
            in: result,
            template: "[redacted-endpoint]",
            fallback: "[redacted-endpoint]"
        )
        result = replace(
            pattern: #"(?<![\p{L}\p{N}.-])[\p{L}][\p{L}\p{N}-]{0,61}:\d{1,5}(?![\p{L}\p{N}])"#,
            in: result,
            template: "[redacted-endpoint]",
            fallback: "[redacted-endpoint]"
        )
        result = replace(
            pattern: #"(?<![\p{L}\p{N}.-])(?:[\p{L}\p{N}](?:[\p{L}\p{N}-]{0,61}[\p{L}\p{N}])?\.)+(?:local|localhost|invalid|test|example|lan|home|arpa)(?![\p{L}\p{N}.-])"#,
            in: result,
            template: "[redacted-endpoint]",
            fallback: "[redacted-endpoint]"
        )
        result = replace(
            pattern: #"(?<![\p{L}\p{N}.-])localhost(?![\p{L}\p{N}.-])"#,
            in: result,
            template: "[redacted-endpoint]",
            fallback: "[redacted-endpoint]"
        )
        return result
    }

    private static func replace(
        pattern: String,
        in value: String,
        template: String,
        fallback: String = "[redacted-secret]"
    ) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return fallback
        }
        let range = NSRange(value.startIndex..., in: value)
        return regex.stringByReplacingMatches(in: value, range: range, withTemplate: template)
    }

    private static func bound(_ value: String, limit: Int) -> String {
        guard value.count > limit else { return value }
        let suffix = "[truncated]"
        let kept = max(0, limit - suffix.count)
        return String(value.prefix(kept)) + suffix
    }
}
