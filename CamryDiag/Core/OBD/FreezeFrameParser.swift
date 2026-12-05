import Foundation

enum FreezeFrameParseError: Error, LocalizedError, Equatable, Sendable {
    case noData
    case adapterError(String)
    case malformed(String)
    case negativeResponse(nrc: UInt8?)
    case wrongService(expected: UInt8, actual: UInt8)
    case wrongPID(expected: UInt8, actual: UInt8)
    case wrongFrame(expected: UInt8, actual: UInt8)
    case invalidPayloadLength(expected: Int, actual: Int)
    case multipleResponses

    var errorDescription: String? {
        switch self {
        case .noData: return "Адаптер не получил ответа от ECU."
        case .adapterError(let message): return "Ошибка адаптера: \(message)"
        case .malformed(let message): return message
        case .negativeResponse(let nrc):
            let suffix = nrc.map { String(format: " NRC %02X", $0) } ?? ""
            return "ECU вернул отрицательный ответ\(suffix)."
        case .wrongService(let expected, let actual):
            return "Ожидался ответ \(String(format: "%02X", expected)), получен \(String(format: "%02X", actual))."
        case .wrongPID(let expected, let actual):
            return "Ожидался PID \(String(format: "%02X", expected)), получен \(String(format: "%02X", actual))."
        case .wrongFrame(let expected, let actual):
            return "Ожидался кадр \(String(format: "%02X", expected)), получен \(String(format: "%02X", actual))."
        case .invalidPayloadLength(let expected, let actual):
            return "Некорректная длина ответа: ожидалось \(expected) байт, получено \(actual)."
        case .multipleResponses: return "Получено несколько ответов ECU: разбор неоднозначен."
        }
    }
}

struct FreezeFrameParsedResponse: Equatable, Sendable {
    let pid: UInt8
    let frame: UInt8
    let payload: [UInt8]
    let rawResponse: String
    let source: DTCSource
}

enum FreezeFramePayloadLayout {
    static func expectedByteCount(for pid: UInt8) -> Int? {
        switch pid {
        case 0x00: return 4
        case 0x02: return 2
        case 0x0C: return 2
        case 0x05, 0x0D: return 1
        default: return nil
        }
    }
}

enum FreezeFrameParser {
    static func parse(
        responses: [String],
        expectingPID expectedPID: UInt8,
        frame expectedFrame: UInt8
    ) throws -> FreezeFrameParsedResponse {
        let command = commandString(pid: expectedPID, frame: expectedFrame)
        var frames: [String] = []
        for response in responses {
            let trimmed = response.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            frames.append(contentsOf: splitPromptFrames(trimmed))
        }
        let normalized = frames.compactMap { normalize($0, command: command) }
        guard normalized.count <= 1 else { throw FreezeFrameParseError.multipleResponses }
        guard let frame = normalized.first else {
            throw FreezeFrameParseError.malformed("Пустой ответ адаптера.")
        }
        return try parseFrame(
            frame,
            expectingPID: expectedPID,
            frame: expectedFrame
        )
    }

    static func parse(
        _ response: String,
        expectingPID expectedPID: UInt8,
        frame expectedFrame: UInt8
    ) throws -> FreezeFrameParsedResponse {
        try parse(
            responses: [response],
            expectingPID: expectedPID,
            frame: expectedFrame
        )
    }

    private static func parseFrame(
        _ response: String,
        expectingPID expectedPID: UInt8,
        frame expectedFrame: UInt8
    ) throws -> FreezeFrameParsedResponse {
        let bytes: [UInt8]
        do {
            bytes = try OBDParser.responseBytes(from: response)
        } catch let error as OBDParseError {
            throw mapped(error)
        } catch {
            throw FreezeFrameParseError.malformed(String(describing: error))
        }

        guard !bytes.isEmpty else {
            throw FreezeFrameParseError.malformed("Пустой ответ адаптера.")
        }
        if bytes[0] == 0x7F {
            guard bytes.count >= 2 else {
                throw FreezeFrameParseError.malformed("Неполный отрицательный ответ.")
            }
            guard bytes[1] == 0x02 else {
                throw FreezeFrameParseError.wrongService(expected: 0x02, actual: bytes[1])
            }
            throw FreezeFrameParseError.negativeResponse(
                nrc: bytes.count > 2 ? bytes[2] : nil
            )
        }
        guard bytes.count >= 3 else {
            throw FreezeFrameParseError.malformed("Неполный ответ Mode 02.")
        }
        guard bytes[0] == 0x42 else {
            throw FreezeFrameParseError.wrongService(expected: 0x42, actual: bytes[0])
        }
        guard bytes[1] == expectedPID else {
            throw FreezeFrameParseError.wrongPID(expected: expectedPID, actual: bytes[1])
        }
        guard bytes[2] == expectedFrame else {
            throw FreezeFrameParseError.wrongFrame(expected: expectedFrame, actual: bytes[2])
        }

        guard let expectedLength = FreezeFramePayloadLayout.expectedByteCount(for: expectedPID) else {
            throw FreezeFrameParseError.malformed(
                "Неизвестный PID Mode 02 \(String(format: "%02X", expectedPID))."
            )
        }
        let payload = Array(bytes.dropFirst(3))
        guard payload.count == expectedLength else {
            throw FreezeFrameParseError.invalidPayloadLength(
                expected: expectedLength,
                actual: payload.count
            )
        }

        return FreezeFrameParsedResponse(
            pid: bytes[1],
            frame: bytes[2],
            payload: payload,
            rawResponse: response,
            source: .unknown(headersDisabled: true)
        )
    }

    static func supportedPIDs(from response: FreezeFrameParsedResponse) throws -> Set<UInt8> {
        guard response.pid == 0x00 else {
            throw FreezeFrameParseError.wrongPID(expected: 0x00, actual: response.pid)
        }
        guard response.payload.count == 4 else {
            throw FreezeFrameParseError.invalidPayloadLength(
                expected: 4,
                actual: response.payload.count
            )
        }

        var result: Set<UInt8> = []
        for byteIndex in 0..<4 {
            let byte = response.payload[byteIndex]
            for bit in stride(from: 7, through: 0, by: -1) where byte & (UInt8(1) << bit) != 0 {
                let pid = byteIndex * 8 + (7 - bit) + 1
                if pid <= 0x20 {
                    result.insert(UInt8(pid))
                }
            }
        }
        return result
    }

    static func triggeringDTC(from response: FreezeFrameParsedResponse) throws -> DiagnosticCode? {
        guard response.pid == 0x02 else {
            throw FreezeFrameParseError.wrongPID(expected: 0x02, actual: response.pid)
        }
        guard response.payload.count == 2 else {
            throw FreezeFrameParseError.invalidPayloadLength(
                expected: 2,
                actual: response.payload.count
            )
        }
        guard response.payload[0] != 0 || response.payload[1] != 0 else {
            return nil
        }
        return DTCParser.decodeDTC(
            high: response.payload[0],
            low: response.payload[1],
            service: .stored
        )
    }

    private static func commandString(pid: UInt8, frame: UInt8) -> String {
        String(format: "02%02X%02X", pid, frame)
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

    private static func normalize(_ frame: String, command: String) -> String? {
        let hasPrompt = frame.contains(">")
        let body = frame.replacingOccurrences(of: ">", with: "")
        var kept: [String] = []

        for rawLine in body.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let compact = line.components(separatedBy: .whitespacesAndNewlines).joined().uppercased()
            guard compact != command.uppercased() else { continue }
            guard !compact.localizedCaseInsensitiveContains("SEARCHING...") else { continue }
            guard !compact.localizedCaseInsensitiveContains("BUS INIT: ...OK") else { continue }
            kept.append(line)
        }

        guard !kept.isEmpty else { return nil }
        return kept.joined(separator: "\r") + (hasPrompt ? ">" : "")
    }

    private static func mapped(_ error: OBDParseError) -> FreezeFrameParseError {
        switch error {
        case .noData: return .noData
        case .adapterError(let message): return .adapterError(message)
        case .invalidHex: return .malformed("Некорректный HEX-ответ адаптера.")
        case .incompleteResponse: return .malformed("Неполный ответ адаптера.")
        case .multipleResponses: return .multipleResponses
        case .negativeResponse: return .negativeResponse(nrc: nil)
        case .dtcCountMismatch(let expected, let actual):
            return .malformed("Счётчик DTC (\(expected)) не совпал с числом codes (\(actual)).")
        }
    }
}
