import Foundation

struct LiveParameter: Identifiable {
    let id = UUID()
    let name: String
    let value: String
    let unit: String
}

struct DiagnosticCode: Identifiable {
    let id = UUID()
    let code: String
    let description: String
}

enum OBDParser {
    static func bytes(from response: String) -> [UInt8] {
        let cleaned = response
            .replacingOccurrences(of: ">", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "SEARCHING...", with: "")
            .replacingOccurrences(of: "NO DATA", with: "")
        return cleaned
            .split(whereSeparator: { $0 == " " || $0 == "\t" })
            .compactMap { UInt8($0, radix: 16) }
    }

    static func parseRPM(_ response: String) -> Double? {
        let b = bytes(from: response)
        guard let i = b.firstIndex(of: 0x41),
              b.count > i + 2, b[i + 1] == 0x0C else { return nil }
        return Double(Int(b[i + 2]) * 256 + Int(b[i + 3])) / 4.0
    }

    static func parseCoolant(_ response: String) -> Int? {
        let b = bytes(from: response)
        guard let i = b.firstIndex(of: 0x41),
              b.count > i + 2, b[i + 1] == 0x05 else { return nil }
        return Int(b[i + 2]) - 40
    }

    static func parseSpeed(_ response: String) -> Int? {
        let b = bytes(from: response)
        guard let i = b.firstIndex(of: 0x41),
              b.count > i + 2, b[i + 1] == 0x0D else { return nil }
        return Int(b[i + 2])
    }

    static func parseDTCs(_ response: String) -> [String] {
        let b = bytes(from: response)
        guard let i = b.firstIndex(of: 0x43), i + 1 < b.count else { return [] }
        let payload = Array(b.dropFirst(i + 1))
        let prefixes = ["P", "C", "B", "U"]
        var result: [String] = []
        for pair in stride(from: 0, to: payload.count - 1, by: 2) {
            let a = Int(payload[pair])
            let c = Int(payload[pair + 1])
            if a == 0 && c == 0 { continue }
            let prefix = prefixes[(a & 0xC0) >> 6]
            let digit1 = (a & 0x30) >> 4
            let digit2 = a & 0x0F
            result.append(String(format: "%@%1X%1X%02X", prefix, digit1, digit2, c))
        }
        return result
    }
}
