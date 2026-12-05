import Foundation

enum OBDCommand: String, CaseIterable, Sendable {
    case supportedPIDs = "0100"
    case supportedPIDs21To40 = "0120"
    case supportedPIDs41To60 = "0140"
    case supportedPIDs61To80 = "0160"
    case supportedPIDs81ToA0 = "0180"
    case supportedPIDsA1ToC0 = "01A0"
    case supportedPIDsC1ToE0 = "01C0"
    case supportedPIDsE1ToFF = "01E0"
    case rpm = "010C"
    case coolant = "0105"
    case speed = "010D"
    case readCodes = "03"
    case readPendingCodes = "07"
    case readPermanentCodes = "0A"
}

enum FreezeFramePID: UInt8, CaseIterable, Sendable {
    case supportedPIDs = 0x00
    case triggeringDTC = 0x02
    case rpm = 0x0C
    case coolant = 0x05
    case speed = 0x0D
}

enum FreezeFrameCommand {
    private static let hexCharacters = CharacterSet(
        charactersIn: "0123456789ABCDEFabcdef"
    )
    private static let allowedPIDs = Set(FreezeFramePID.allCases.map(\.rawValue))

    static func make(pid: FreezeFramePID, frame: UInt8) -> String {
        String(format: "02%02X%02X", pid.rawValue, frame)
    }

    static func parse(_ command: String) -> (pid: UInt8, frame: UInt8)? {
        guard command.count == 6,
              command.unicodeScalars.allSatisfy({ hexCharacters.contains($0) }) else {
            return nil
        }
        let normalized = command.uppercased()
        guard normalized.hasPrefix("02"),
              let pid = UInt8(String(normalized.dropFirst(2).prefix(2)), radix: 16),
              let frame = UInt8(String(normalized.suffix(2)), radix: 16),
              allowedPIDs.contains(pid) else {
            return nil
        }
        return (pid, frame)
    }

    static func isAllowed(_ command: String) -> Bool {
        parse(command) != nil
    }
}
