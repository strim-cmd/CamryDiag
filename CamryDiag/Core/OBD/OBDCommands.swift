enum OBDCommand: String, Sendable {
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
}
