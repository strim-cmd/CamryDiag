import Foundation

enum DTCParseError: Error, LocalizedError, Equatable, Sendable {
    case noData
    case adapterError(String)
    case invalidHex
    case incompleteResponse
    case multipleResponses
    case negativeResponse(nrc: UInt8?)
    case wrongService(expected: UInt8, actual: UInt8)
    case dtcCountMismatch(expected: Int, actual: Int)
    case oddPayloadLength(Int)
    case truncatedDTC

    var errorDescription: String? {
        switch self {
        case .noData: return "Адаптер не получил ответа от ECU."
        case .adapterError(let message): return "Ошибка адаптера: \(message)"
        case .invalidHex: return "Некорректный HEX-ответ адаптера."
        case .incompleteResponse: return "Неполный ответ адаптера."
        case .multipleResponses:
            return "Получено несколько ответов ECU: ответы не объединяются."
        case .negativeResponse(let nrc):
            let suffix = nrc.map { String(format: " NRC %02X", $0) } ?? ""
            return "ECU вернул отрицательный ответ\(suffix)."
        case .wrongService(let expected, let actual):
            return String(
                format: "Ожидался положительный ответ %02X, получен %02X.",
                expected,
                actual
            )
        case .dtcCountMismatch(let expected, let actual):
            return "Счётчик DTC (\(expected)) не совпадает с числом codes (\(actual))."
        case .oddPayloadLength(let count):
            return "Нечётная длина payload DTC: \(count) байт."
        case .truncatedDTC:
            return "Ответ обрезан внутри пары байтов DTC."
        }
    }
}

struct DTCParsedResponse: Equatable, Sendable {
    let service: DTCService
    let codes: [DiagnosticCode]
    let rawResponses: [String]
    let source: DTCSource
}

enum DTCParser {
    static func parse(_ response: String, for service: DTCService) throws -> DTCParsedResponse {
        try parse(responses: [response], for: service)
    }

    static func parse(responses: [String], for service: DTCService) throws -> DTCParsedResponse {
        let frames = responses
            .flatMap { splitPromptFrames($0) }
            .compactMap { normalize($0, for: service) }
            .filter { !$0.isEmpty }

        guard !frames.isEmpty else { throw DTCParseError.incompleteResponse }
        guard frames.count == 1 else { throw DTCParseError.multipleResponses }

        let codes = try parseCodes(in: frames[0], for: service)
        return DTCParsedResponse(
            service: service,
            codes: codes,
            rawResponses: frames,
            source: .unknown(headersDisabled: true)
        )
    }

    private static func splitPromptFrames(_ response: String) -> [String] {
        var frames: [String] = []
        var current = ""
        for character in response {
            current.append(character)
            if character == ">" {
                frames.append(current)
                current = ""
            }
        }
        if !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            frames.append(current)
        }
        return frames
    }

    private static func normalize(_ frame: String, for service: DTCService) -> String? {
        let hasPrompt = frame.contains(">")
        let body = frame.replacingOccurrences(of: ">", with: "")
        let command = service.rawValue.uppercased()
        var kept: [String] = []

        for rawLine in body.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let compact = line.components(separatedBy: .whitespacesAndNewlines).joined().uppercased()
            guard compact != command else { continue }
            guard !compact.localizedCaseInsensitiveContains("SEARCHING...") else { continue }
            guard !compact.localizedCaseInsensitiveContains("BUS INIT: ...OK") else { continue }
            kept.append(line)
        }

        guard !kept.isEmpty else { return nil }
        return kept.joined(separator: "\r") + (hasPrompt ? ">" : "")
    }

    private static func parseCodes(in frame: String, for service: DTCService) throws -> [DiagnosticCode] {
        let bytes: [UInt8]
        do {
            bytes = try OBDParser.responseBytes(from: frame)
        } catch let error as OBDParseError {
            throw map(error)
        } catch {
            throw DTCParseError.incompleteResponse
        }

        if bytes.first == 0x7F {
            let request = service.requestByte
            if bytes.count >= 2, bytes[1] != request {
                throw DTCParseError.wrongService(expected: request, actual: bytes[1])
            }
            throw DTCParseError.negativeResponse(nrc: bytes.count >= 3 ? bytes[2] : nil)
        }

        let expected = service.positiveResponse
        guard let actual = bytes.first else { throw DTCParseError.incompleteResponse }
        guard actual == expected else {
            throw DTCParseError.wrongService(expected: expected, actual: actual)
        }
        guard bytes.count >= 2 else { throw DTCParseError.incompleteResponse }

        let declaredCount = Int(bytes[1])
        let payload = Array(bytes.dropFirst(2))
        var codes: [DiagnosticCode] = []

        if declaredCount == 0 {
            guard payload.count % 2 == 0 else { throw DTCParseError.oddPayloadLength(payload.count) }
            var extra = 0
            for index in stride(from: 0, to: payload.count, by: 2) {
                if payload[index] != 0 || payload[index + 1] != 0 { extra += 1 }
            }
            guard extra == 0 else {
                throw DTCParseError.dtcCountMismatch(expected: 0, actual: extra)
            }
            return []
        }

        let requiredLength = declaredCount * 2
        guard payload.count >= requiredLength else { throw DTCParseError.truncatedDTC }

        for index in stride(from: 0, to: requiredLength, by: 2) {
            let high = payload[index]
            let low = payload[index + 1]
            guard high != 0 || low != 0 else {
                throw DTCParseError.dtcCountMismatch(expected: declaredCount, actual: codes.count)
            }
            codes.append(decodeDTC(high: high, low: low, service: service))
        }

        let padding = Array(payload.dropFirst(requiredLength))
        guard padding.count % 2 == 0 else { throw DTCParseError.oddPayloadLength(padding.count) }
        var extra = 0
        for index in stride(from: 0, to: padding.count, by: 2) {
            if padding[index] != 0 || padding[index + 1] != 0 { extra += 1 }
        }
        guard extra == 0 else {
            throw DTCParseError.dtcCountMismatch(expected: declaredCount, actual: codes.count + extra)
        }
        guard codes.count == declaredCount else {
            throw DTCParseError.dtcCountMismatch(expected: declaredCount, actual: codes.count)
        }

        return codes
    }

    static func decodeDTC(high: UInt8, low: UInt8, service: DTCService) -> DiagnosticCode {
        let prefixes = ["P", "C", "B", "U"]
        let prefix = prefixes[Int((high & 0xC0) >> 6)]
        let digit1 = (high & 0x30) >> 4
        let digit2 = high & 0x0F
        let value = DTCValue(high: high, low: low)
        let code = String(format: "%@%1X%1X%02X", prefix, digit1, digit2, low)
        return DiagnosticCode(
            code: code,
            rawValue: value.raw,
            category: service.category,
            source: .unknown(headersDisabled: true),
            service: service
        )
    }

    private static func map(_ error: OBDParseError) -> DTCParseError {
        switch error {
        case .noData: return .noData
        case .adapterError(let message): return .adapterError(message)
        case .invalidHex: return .invalidHex
        case .multipleResponses: return .multipleResponses
        case .negativeResponse: return .negativeResponse(nrc: nil)
        case .dtcCountMismatch(let expected, let actual):
            return .dtcCountMismatch(expected: expected, actual: actual)
        case .incompleteResponse:
            return .incompleteResponse
        }
    }
}
