import Foundation

enum FreezeFrameDecoderError: Error, LocalizedError, Equatable, Sendable {
    case unsupportedPID(UInt8)
    case metadataMissing(String)
    case decoderNotImplemented(String)
    case payloadLengthMismatch(expected: Int, actual: Int)

    var errorDescription: String? {
        switch self {
        case .unsupportedPID(let pid):
            return "PID Mode 02 \(String(format: "%02X", pid)) не поддерживается декодером."
        case .metadataMissing(let identifier):
            return "Нет метаданных для \(identifier)."
        case .decoderNotImplemented(let reason):
            return "Декодер не реализован: \(reason)"
        case .payloadLengthMismatch(let expected, let actual):
            return "Некорректная длина ответа: ожидалось \(expected) байт, получено \(actual)."
        }
    }
}

enum FreezeFrameDecoder {
    static let managedParameters: [OBDParameterID: UInt8] = [
        .engineRPM: 0x0C,
        .coolantTemperature: 0x05,
        .vehicleSpeed: 0x0D
    ]

    static func pid(for id: OBDParameterID) -> UInt8? {
        managedParameters[id]
    }

    static func parameter(for pid: UInt8) -> OBDParameterID? {
        managedParameters.first { $0.value == pid }?.key
    }

    static func decode(
        _ response: FreezeFrameParsedResponse,
        at date: Date = Date()
    ) throws -> FreezeFrameValue {
        guard let id = parameter(for: response.pid) else {
            throw FreezeFrameDecoderError.unsupportedPID(response.pid)
        }
        guard let metadata = OBDMetadataCatalog.metadata(for: id) else {
            throw FreezeFrameDecoderError.metadataMissing(id.rawValue)
        }
        guard case .implemented(let decoderID) = metadata.technical.decoderStatus else {
            throw FreezeFrameDecoderError.decoderNotImplemented(id.rawValue)
        }
        guard response.payload.count == metadata.standard.payloadByteCount else {
            throw FreezeFrameDecoderError.payloadLengthMismatch(
                expected: metadata.standard.payloadByteCount,
                actual: response.payload.count
            )
        }

        let value = try OBDLiveDataDecoder.decodePayload(id, from: response.payload)
        try OBDLiveDataDecoder.validateValue(value, for: metadata)
        let decoded = OBDDecodedValue(
            id: id,
            value: value,
            unit: metadata.standard.unit,
            rawResponse: response.rawResponse,
            rawBytes: response.payload,
            decoderID: decoderID,
            decodedAt: date
        )
        return FreezeFrameValue(decoded: decoded, frame: response.frame, pid: response.pid)
    }
}
