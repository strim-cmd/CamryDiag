enum OBDCommand: String, Sendable {
    case rpm = "010C"
    case coolant = "0105"
    case speed = "010D"
    case readCodes = "03"
}
