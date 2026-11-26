import Foundation

enum ELMFrameClassification: Equatable, Sendable {
    case completedResponse(String)
    case incompleteResponse
    case emptyResponse
    case echo
    case adapterInfo(String)
    case searching
    case busInitOK
    case noData
    case adapterError(String)
    case negativeResponse
    case multipleResponses
    case unexpected(String)
}

struct ELMExtractedFrame: Equatable, Sendable {
    let sequence: UInt64
    let text: String
    let isActive: Bool
}

enum ELMFraming {
    static func append(_ chunk: String, to buffer: inout String) {
        buffer += chunk
    }

    static func extractFrames(
        from buffer: inout String,
        sequence: UInt64,
        activeSequence: UInt64
    ) -> [ELMExtractedFrame] {
        var frames: [ELMExtractedFrame] = []
        while let promptIndex = buffer.firstIndex(of: ">") {
            let responseEnd = buffer.index(after: promptIndex)
            let text = String(buffer[..<responseEnd])
            buffer = String(buffer[responseEnd...])
            frames.append(
                ELMExtractedFrame(
                    sequence: sequence,
                    text: text,
                    isActive: sequence == activeSequence
                )
            )
        }
        return frames
    }

    static func exceedsLimit(currentBytes: Int, chunkBytes: Int, limit: Int) -> Bool {
        currentBytes + chunkBytes > limit
    }
}

enum ELMFrameClassifier {
    private static let hexCharacters = CharacterSet(charactersIn: "0123456789ABCDEFabcdef")
    private static let searchingMarkers = ["SEARCHING..."]
    private static let busInitOKMarkers = ["BUS INIT: ...OK"]
    private static let adapterInfoPrefixes = ["OK", "ELM", "OBDLINK", "ISO", "SAE", "AUTO"]
    private static let adapterInfoCommands = ["ATI", "ATDP"]
    private static let adapterErrorMarkers = [
        "NO DATA",
        "STOPPED",
        "UNABLE TO CONNECT",
        "BUS INIT: ...ERROR",
        "BUFFER FULL",
        "CAN ERROR",
        "DATA ERROR",
        "<DATA ERROR",
        "RX ERROR",
        "BUS BUSY",
        "BUS ERROR",
        "FB ERROR",
        "LV RESET",
        "ACT ALERT",
        "LP ALERT"
    ]

    static func classify(_ frame: String, command: String?) -> ELMFrameClassification {
        guard frame.contains(">") else { return .incompleteResponse }

        let body = frame.replacingOccurrences(of: ">", with: "\r")
        let lines = body.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let normalizedCommand = command.map { compact($0) }
        var kept: [String] = []
        var echoCount = 0
        var hadSearchingMarker = false
        var hadBusInitOKMarker = false

        for line in lines {
            if let normalizedCommand, compact(line) == normalizedCommand {
                echoCount += 1
                continue
            }
            if searchingMarkers.contains(where: { line.localizedCaseInsensitiveContains($0) }) {
                hadSearchingMarker = true
                continue
            }
            if busInitOKMarkers.contains(where: { line.localizedCaseInsensitiveContains($0) }) {
                hadBusInitOKMarker = true
                continue
            }
            kept.append(line)
        }

        if kept.isEmpty {
            if hadBusInitOKMarker { return .busInitOK }
            if hadSearchingMarker { return .searching }
            if echoCount > 0 { return .echo }
            return .emptyResponse
        }

        for line in kept {
            let normalized = line.uppercased()
            if normalized == "?" { return .adapterError("?") }
            if normalized.contains("NO DATA") { return .noData }
            if adapterErrorMarkers.contains(where: { normalized.contains($0) }) {
                return .adapterError(line)
            }
            if normalized.hasPrefix("ERR") { return .adapterError(line) }
        }

        let isATCommand = normalizedCommand?.hasPrefix("AT") == true
        if let normalizedCommand, adapterInfoCommands.contains(normalizedCommand),
           kept.allSatisfy({ !isHexToken($0) }) {
            return .adapterInfo(canonical(kept))
        }

        if isATCommand, kept.allSatisfy({ line in
            guard !isHexToken(line) else { return false }
            let normalizedLine = compact(line)
            return adapterInfoPrefixes.contains(where: { normalizedLine.hasPrefix($0) })
        }) {
            return .adapterInfo(canonical(kept))
        }

        if kept.allSatisfy(isHexToken) {
            if kept.count > 1 { return .multipleResponses }
            if compactHex(kept[0]).uppercased().hasPrefix("7F") {
                return .negativeResponse
            }
            return .completedResponse(canonical(kept))
        }

        return .unexpected(canonical(kept))
    }

    private static func canonical(_ lines: [String]) -> String {
        lines.joined(separator: "\r") + ">"
    }

    private static func compact(_ value: String) -> String {
        value.components(separatedBy: .whitespacesAndNewlines).joined().uppercased()
    }

    private static func compactHex(_ value: String) -> String {
        value.components(separatedBy: .whitespacesAndNewlines).joined()
    }

    private static func isHexToken(_ value: String) -> Bool {
        let token = compactHex(value)
        guard !token.isEmpty, token.count % 2 == 0 else { return false }
        return token.unicodeScalars.allSatisfy { hexCharacters.contains($0) }
    }
}
