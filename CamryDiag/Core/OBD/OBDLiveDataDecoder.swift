import Foundation

enum OBDLiveDataDecoderError: Error, Equatable, Sendable, LocalizedError {
    case metadataMissing(String)
    case decoderNotImplemented(String)
    case emptyResponse
    case noData
    case negativeResponse
    case multipleResponses
    case malformed(String)
    case invalidService(actual: UInt8)
    case wrongPID(expected: UInt8, actual: UInt8)
    case invalidPayloadLength(expected: Int, actual: Int)
    case valueOutOfRange(value: Double, minimum: Double, maximum: Double)

    var errorDescription: String? {
        switch self {
        case .metadataMissing(let identifier): return "Нет метаданных для \(identifier)."
        case .decoderNotImplemented(let reason): return "Декодер не реализован: \(reason)"
        case .emptyResponse: return "Пустой ответ адаптера."
        case .noData: return "Адаптер не получил ответа от ECU."
        case .negativeResponse: return "ECU вернул отрицательный ответ."
        case .multipleResponses: return "Получено несколько ответов ECU: разбор неоднозначен."
        case .malformed(let message): return message
        case .invalidService(let actual):
            return "Ожидался ответ Mode 01 (41), получен \(String(format: "%02X", actual))."
        case .wrongPID(let expected, let actual):
            return "Ожидался PID \(String(format: "%02X", expected)), получен \(String(format: "%02X", actual))."
        case .invalidPayloadLength(let expected, let actual):
            return "Некорректная длина ответа: ожидалось \(expected) байт, получено \(actual)."
        case .valueOutOfRange(let value, let minimum, let maximum):
            return "Значение \(value) вне диапазона \(minimum)…\(maximum)."
        }
    }
}

struct OBDDecodedValue: Equatable, Sendable {
    let id: OBDParameterID
    let value: Double
    let unit: String?
    let rawResponse: String
    let rawBytes: [UInt8]
    let decoderID: String
    let decodedAt: Date
}

enum OBDLiveDataDecoder {
    private static let payloadDecoders: [OBDParameterID: ([UInt8]) throws -> Double] = [
        .engineRPM: { bytes in
            Double(Int(bytes[0]) * 256 + Int(bytes[1])) / 4.0
        },
        .coolantTemperature: { bytes in
            Double(Int(bytes[0]) - 40)
        },
        .vehicleSpeed: { bytes in
            Double(bytes[0])
        }
    ]

    static func decode(
        _ id: OBDParameterID,
        from response: String,
        at date: Date = Date()
    ) throws -> OBDDecodedValue {
        guard let metadata = OBDMetadataCatalog.metadata(for: id) else {
            throw OBDLiveDataDecoderError.metadataMissing(id.rawValue)
        }
        return try decode(metadata: metadata, from: response, at: date)
    }

    static func decode(
        metadata: OBDPIDMetadata,
        from response: String,
        at date: Date = Date()
    ) throws -> OBDDecodedValue {
        guard case .implemented(let decoderID) = metadata.technical.decoderStatus else {
            let reason: String
            if case .notImplemented(let value) = metadata.technical.decoderStatus {
                reason = value
            } else {
                reason = "unknown"
            }
            throw OBDLiveDataDecoderError.decoderNotImplemented(reason)
        }

        guard !response.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw OBDLiveDataDecoderError.emptyResponse
        }

        let bytes: [UInt8]
        do {
            bytes = try OBDParser.responseBytes(from: response)
        } catch let error as OBDParseError {
            throw mapped(error)
        } catch {
            throw OBDLiveDataDecoderError.malformed(String(describing: error))
        }

        guard let service = bytes.first else {
            throw OBDLiveDataDecoderError.emptyResponse
        }
        if service == 0x7F {
            throw OBDLiveDataDecoderError.negativeResponse
        }
        let expectedResponseService = metadata.standard.service + 0x40
        guard service == expectedResponseService else {
            throw OBDLiveDataDecoderError.invalidService(actual: service)
        }
        guard bytes.count == metadata.expectedResponseByteCount else {
            throw OBDLiveDataDecoderError.invalidPayloadLength(
                expected: metadata.expectedResponseByteCount,
                actual: bytes.count
            )
        }
        guard bytes[1] == metadata.standard.pid else {
            throw OBDLiveDataDecoderError.wrongPID(
                expected: metadata.standard.pid,
                actual: bytes[1]
            )
        }

        let payload = Array(bytes.dropFirst(2))
        let value = try decodePayload(metadata.id, from: payload)
        try validateValue(value, for: metadata.id)

        return OBDDecodedValue(
            id: metadata.id,
            value: value,
            unit: metadata.standard.unit,
            rawResponse: response,
            rawBytes: bytes,
            decoderID: decoderID,
            decodedAt: date
        )
    }

    static func decodePayload(_ id: OBDParameterID, from payload: [UInt8]) throws -> Double {
        guard let decoder = payloadDecoders[id] else {
            throw OBDLiveDataDecoderError.decoderNotImplemented(id.rawValue)
        }
        return try decoder(payload)
    }

    static func validateValue(_ value: Double, for id: OBDParameterID) throws {
        guard let metadata = OBDMetadataCatalog.metadata(for: id) else {
            throw OBDLiveDataDecoderError.metadataMissing(id.rawValue)
        }
        if let minimum = metadata.standard.minimum, value < minimum {
            throw OBDLiveDataDecoderError.valueOutOfRange(
                value: value,
                minimum: minimum,
                maximum: metadata.standard.maximum ?? minimum
            )
        }
        if let maximum = metadata.standard.maximum, value > maximum {
            throw OBDLiveDataDecoderError.valueOutOfRange(
                value: value,
                minimum: metadata.standard.minimum ?? maximum,
                maximum: maximum
            )
        }
    }

    private static func mapped(_ error: OBDParseError) -> OBDLiveDataDecoderError {
        switch error {
        case .noData: return .noData
        case .negativeResponse: return .negativeResponse
        case .multipleResponses: return .multipleResponses
        case .adapterError(let message): return .malformed(message)
        case .invalidHex: return .malformed("Некорректный HEX-ответ адаптера.")
        case .incompleteResponse: return .malformed("Неполный ответ адаптера.")
        case .dtcCountMismatch(let expected, let actual):
            return .malformed("Счётчик DTC (\(expected)) не совпал с числом codes (\(actual)).")
        }
    }
}
