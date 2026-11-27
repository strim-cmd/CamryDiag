import Foundation

enum OBDParseError: Error, LocalizedError, Equatable, Sendable {
    case noData
    case adapterError(String)
    case invalidHex
    case incompleteResponse
    case multipleResponses
    case negativeResponse
    case dtcCountMismatch(expected: Int, actual: Int)

    var errorDescription: String? {
        switch self {
        case .noData: return "Адаптер не получил ответа от ECU."
        case .adapterError(let message): return "Ошибка адаптера: \(message)"
        case .invalidHex: return "Некорректный HEX-ответ адаптера."
        case .incompleteResponse: return "Неполный ответ адаптера."
        case .multipleResponses: return "Получено несколько ответов ECU: разбор неоднозначен."
        case .negativeResponse: return "ECU вернул отрицательный ответ."
        case .dtcCountMismatch(let expected, let actual):
            return "Счётчик DTC (\(expected)) не совпадает с числом codes (\(actual))."
        }
    }
}

enum OBDParser {
    private static let ignorableMarkers = ["SEARCHING...", "BUS INIT: ...OK"]

    private static let errorMarkers: [(marker: String, error: OBDParseError)] = [
        (marker: "NO DATA", error: .noData),
        (marker: "STOPPED", error: .adapterError("STOPPED")),
        (marker: "CAN ERROR", error: .adapterError("CAN ERROR")),
        (marker: "UNABLE TO CONNECT", error: .adapterError("UNABLE TO CONNECT")),
        (marker: "BUS INIT: ...ERROR", error: .adapterError("BUS INIT: ...ERROR")),
        (marker: "BUFFER FULL", error: .adapterError("BUFFER FULL")),
        (marker: "DATA ERROR", error: .adapterError("DATA ERROR")),
        (marker: "RX ERROR", error: .adapterError("RX ERROR")),
        (marker: "BUS BUSY", error: .adapterError("BUS BUSY")),
        (marker: "BUS ERROR", error: .adapterError("BUS ERROR")),
        (marker: "FB ERROR", error: .adapterError("FB ERROR")),
        (marker: "LV RESET", error: .adapterError("LV RESET")),
        (marker: "OK", error: .incompleteResponse)
    ]

    static func bytes(from response: String) -> [UInt8] {
        (try? responseBytes(from: response)) ?? []
    }

    static func responseBytes(from response: String) throws -> [UInt8] {
        var hexLines: [String] = []

        for rawLine in response.replacingOccurrences(of: ">", with: "").components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            guard !ignorableMarkers.contains(where: { line.localizedCaseInsensitiveContains($0) }) else {
                continue
            }

            if let marker = errorMarkers.first(where: { line.localizedCaseInsensitiveContains($0.marker) }) {
                throw marker.error
            }
            hexLines.append(line)
        }

        guard hexLines.count == 1 else {
            if hexLines.isEmpty { throw OBDParseError.incompleteResponse }
            throw OBDParseError.multipleResponses
        }
        return try parseHexLine(hexLines[0])
    }

    private static func parseHexLine(_ line: String) throws -> [UInt8] {
        guard !line.isEmpty else { throw OBDParseError.incompleteResponse }

        if line.rangeOfCharacter(from: .whitespacesAndNewlines) == nil {
            let ascii = Array(line.utf8)
            guard ascii.count % 2 == 0, ascii.allSatisfy({ $0 < 0x80 }) else {
                throw OBDParseError.invalidHex
            }
            var result: [UInt8] = []
            var index = 0
            while index < ascii.count {
                let pair = String(decoding: ascii[index..<(index + 2)], as: UTF8.self)
                guard let byte = UInt8(pair, radix: 16) else {
                    throw OBDParseError.invalidHex
                }
                result.append(byte)
                index += 2
            }
            return result
        }

        let tokens = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
        var result: [UInt8] = []
        for token in tokens {
            guard token.utf8.count == 2,
                  token.utf8.allSatisfy({ $0 < 0x80 }),
                  let byte = UInt8(String(token), radix: 16) else {
                throw OBDParseError.invalidHex
            }
            result.append(byte)
        }
        return result
    }

    private static func serviceBytes(_ service: UInt8, from response: String) throws -> [UInt8] {
        let bytes = try responseBytes(from: response)
        if bytes.first == 0x7F { throw OBDParseError.negativeResponse }
        guard bytes.first == service else { throw OBDParseError.incompleteResponse }
        return bytes
    }

    static func parseRPM(_ response: String) -> Double? {
        guard let b = try? serviceBytes(0x41, from: response),
              b.count == 4, b[1] == 0x0C else { return nil }
        return Double(Int(b[2]) * 256 + Int(b[3])) / 4.0
    }

    static func parseCoolant(_ response: String) -> Int? {
        guard let b = try? serviceBytes(0x41, from: response),
              b.count == 3, b[1] == 0x05 else { return nil }
        return Int(b[2]) - 40
    }

    static func parseSpeed(_ response: String) -> Int? {
        guard let b = try? serviceBytes(0x41, from: response),
              b.count == 3, b[1] == 0x0D else { return nil }
        return Int(b[2])
    }

    static func parseDTCCodes(_ response: String) throws -> [String] {
        let bytes = try serviceBytes(0x43, from: response)
        guard bytes.count >= 2 else { throw OBDParseError.incompleteResponse }

        let declaredCount = Int(bytes[1])
        let payload = Array(bytes.dropFirst(2))

        if declaredCount == 0 {
            var actualCount = 0
            var pairIndex = 0
            while pairIndex + 1 < payload.count {
                if payload[pairIndex] != 0 || payload[pairIndex + 1] != 0 { actualCount += 1 }
                pairIndex += 2
            }
            if payload.count % 2 == 1, let last = payload.last, last != 0 { actualCount += 1 }
            guard actualCount == 0 else {
                throw OBDParseError.dtcCountMismatch(expected: 0, actual: actualCount)
            }
            return []
        }

        guard payload.count >= declaredCount * 2 else { throw OBDParseError.incompleteResponse }

        var codes: [String] = []
        for pair in stride(from: 0, to: declaredCount * 2, by: 2) {
            let high = Int(payload[pair])
            let low = Int(payload[pair + 1])
            guard high != 0 || low != 0 else {
                throw OBDParseError.dtcCountMismatch(expected: declaredCount, actual: codes.count)
            }
            codes.append(decodeDTC(high: high, low: low))
        }

        let padding = Array(payload.dropFirst(declaredCount * 2))
        guard padding.count % 2 == 0 else { throw OBDParseError.incompleteResponse }
        let extraCodes = stride(from: 0, to: padding.count - 1, by: 2).filter {
            padding[$0] != 0 || padding[$0 + 1] != 0
        }
        guard extraCodes.isEmpty else {
            throw OBDParseError.dtcCountMismatch(expected: declaredCount, actual: codes.count + extraCodes.count)
        }
        guard codes.count == declaredCount else {
            throw OBDParseError.dtcCountMismatch(expected: declaredCount, actual: codes.count)
        }

        return codes
    }

    private static func decodeDTC(high: Int, low: Int) -> String {
        let prefixes = ["P", "C", "B", "U"]
        let prefix = prefixes[(high & 0xC0) >> 6]
        let digit1 = (high & 0x30) >> 4
        let digit2 = high & 0x0F
        return String(format: "%@%1X%1X%02X", prefix, digit1, digit2, low)
    }
}

enum OBDPIDBitmapError: Error, Equatable, Sendable, LocalizedError {
    case noData
    case negativeResponse
    case emptyResponse
    case multipleResponses
    case malformedResponse(String)
    case invalidLength(Int)
    case wrongMode(actual: UInt8)
    case wrongPID(expected: UInt8, actual: UInt8)
    case reservedContinuationSet

    var errorDescription: String? {
        switch self {
        case .noData: return "Адаптер не получил ответа от ECU."
        case .negativeResponse: return "ECU вернул отрицательный ответ."
        case .emptyResponse: return "Пустой ответ адаптера."
        case .multipleResponses: return "Получено несколько ответов ECU."
        case .malformedResponse(let message): return message
        case .invalidLength(let count): return "Некорректная длина bitmap: \(count) байт."
        case .wrongMode(let actual): return "Ожидался положительный ответ Mode 01, получен \(String(format: "%02X", actual))."
        case .wrongPID(let expected, let actual):
            return "Ожидался PID \(String(format: "%02X", expected)), получен \(String(format: "%02X", actual))."
        case .reservedContinuationSet: return "Установлен зарезервированный бит продолжения последнего диапазона."
        }
    }
}

struct OBDPIDBitmap: Equatable, Sendable {
    let range: OBDPIDRange
    let bytes: [UInt8]
    let supportedPIDs: [UInt8]
    let hasNextRange: Bool
}

enum OBDProbeClassification: Equatable, Sendable {
    case valid
    case noData
    case negativeResponse
    case malformedResponse
    case emptyResponse
    case multipleResponses
}

struct OBDProbeResult: Equatable, Sendable {
    let classification: OBDProbeClassification
    let rawResponse: String
    let bitmapPayload: [UInt8]?
}

extension OBDParser {
    static func classifySupportedPIDProbe(
        _ response: String,
        for range: OBDPIDRange = .range00
    ) -> OBDProbeResult {
        do {
            let bitmap = try supportedPIDBitmap(response, for: range)
            return OBDProbeResult(
                classification: .valid,
                rawResponse: response,
                bitmapPayload: Array(bitmap.bytes[2..<6])
            )
        } catch let error as OBDPIDBitmapError {
            return OBDProbeResult(
                classification: error.classification,
                rawResponse: response,
                bitmapPayload: nil
            )
        } catch {
            return OBDProbeResult(
                classification: .malformedResponse,
                rawResponse: response,
                bitmapPayload: nil
            )
        }
    }

    static func supportedPIDBitmap(
        _ response: String,
        for range: OBDPIDRange
    ) throws -> OBDPIDBitmap {
        let stripped = response.replacingOccurrences(of: ">", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !stripped.isEmpty else { throw OBDPIDBitmapError.emptyResponse }

        let bytes: [UInt8]
        do {
            bytes = try responseBytes(from: response)
        } catch let error as OBDParseError {
            throw bitmapError(from: error)
        } catch {
            throw OBDPIDBitmapError.malformedResponse(String(describing: error))
        }

        if bytes.first == 0x7F { throw OBDPIDBitmapError.negativeResponse }
        guard bytes.count == 6 else { throw OBDPIDBitmapError.invalidLength(bytes.count) }
        guard bytes[0] == 0x41 else { throw OBDPIDBitmapError.wrongMode(actual: bytes[0]) }
        guard bytes[1] == range.responsePID else {
            throw OBDPIDBitmapError.wrongPID(
                expected: range.responsePID,
                actual: bytes[1]
            )
        }

        let payload = Array(bytes[2..<6])
        let continuationIsSet = (payload[3] & 0x01) != 0
        if range == .rangeE0, continuationIsSet {
            throw OBDPIDBitmapError.reservedContinuationSet
        }

        let bitCount = range == .rangeE0 ? 31 : 32
        var supportedPIDs: [UInt8] = []
        for index in 0..<bitCount {
            let mask: UInt8 = 0x80 >> UInt8(index % 8)
            guard payload[index / 8] & mask != 0 else { continue }
            let value = UInt16(range.firstPID) + UInt16(index)
            if value <= 0xFF {
                supportedPIDs.append(UInt8(value))
            }
        }

        return OBDPIDBitmap(
            range: range,
            bytes: bytes,
            supportedPIDs: supportedPIDs,
            hasNextRange: range.next != nil && continuationIsSet
        )
    }

    private static func bitmapError(from error: OBDParseError) -> OBDPIDBitmapError {
        switch error {
        case .noData: return .noData
        case .negativeResponse: return .negativeResponse
        case .multipleResponses: return .multipleResponses
        case .adapterError(let message): return .malformedResponse(message)
        case .invalidHex: return .malformedResponse("Некорректный HEX-ответ адаптера.")
        case .incompleteResponse: return .malformedResponse("Неполный ответ адаптера.")
        case .dtcCountMismatch(let expected, let actual):
            return .malformedResponse("Счётчик DTC (\(expected)) не совпал с числом codes (\(actual)).")
        }
    }
}

extension OBDPIDBitmapError {
    var classification: OBDProbeClassification {
        switch self {
        case .noData: return .noData
        case .negativeResponse: return .negativeResponse
        case .emptyResponse: return .emptyResponse
        case .multipleResponses: return .multipleResponses
        case .malformedResponse, .invalidLength, .wrongMode, .wrongPID, .reservedContinuationSet:
            return .malformedResponse
        }
    }
}
