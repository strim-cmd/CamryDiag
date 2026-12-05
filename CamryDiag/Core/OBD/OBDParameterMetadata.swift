import Foundation

enum OBDParameterID: String, CaseIterable, Hashable, Sendable {
    case engineRPM
    case coolantTemperature
    case vehicleSpeed
}

enum OBDValueKind: String, Sendable {
    case integer
    case decimal
}

enum OBDDecoderStatus: Equatable, Sendable {
    case implemented(String)
    case notImplemented(String)
}

struct OBDStandardDefinition: Equatable, Sendable {
    let service: UInt8
    let pid: UInt8
    let payloadByteCount: Int
    let unit: String?
    let minimum: Double?
    let maximum: Double?
    let formula: String
    let specification: String
}

struct OBDTechnicalMetadata: Equatable, Sendable {
    let identifier: String
    let command: String
    let valueKind: OBDValueKind
    let decoderStatus: OBDDecoderStatus
}

struct OBDPresentationMetadata: Equatable, Sendable {
    let technicalName: String
    let displayName: String
}

struct OBDPIDMetadata: Equatable, Sendable {
    let id: OBDParameterID
    let standard: OBDStandardDefinition
    let technical: OBDTechnicalMetadata
    let presentation: OBDPresentationMetadata

    var isFullyImplemented: Bool {
        if case .implemented = technical.decoderStatus { return true }
        return false
    }

    var expectedResponseByteCount: Int { 2 + standard.payloadByteCount }
}

enum OBDMetadataCatalog {
    static let all: [OBDPIDMetadata] = [
        OBDPIDMetadata(
            id: .engineRPM,
            standard: OBDStandardDefinition(
                service: 0x01,
                pid: 0x0C,
                payloadByteCount: 2,
                unit: "rpm",
                minimum: 0,
                maximum: 16_383.75,
                formula: "((A * 256) + B) / 4",
                specification: "SAE J1979 / ISO 15031-5 Appendix B"
            ),
            technical: OBDTechnicalMetadata(
                identifier: "obd.mode01.pid0C",
                command: OBDCommand.rpm.rawValue,
                valueKind: .decimal,
                decoderStatus: .implemented("obd.decoder.mode01.pid0C")
            ),
            presentation: OBDPresentationMetadata(
                technicalName: "Engine speed",
                displayName: "Обороты"
            )
        ),
        OBDPIDMetadata(
            id: .coolantTemperature,
            standard: OBDStandardDefinition(
                service: 0x01,
                pid: 0x05,
                payloadByteCount: 1,
                unit: "°C",
                minimum: -40,
                maximum: 215,
                formula: "A - 40",
                specification: "SAE J1979 / ISO 15031-5 Appendix B"
            ),
            technical: OBDTechnicalMetadata(
                identifier: "obd.mode01.pid05",
                command: OBDCommand.coolant.rawValue,
                valueKind: .integer,
                decoderStatus: .implemented("obd.decoder.mode01.pid05")
            ),
            presentation: OBDPresentationMetadata(
                technicalName: "Engine coolant temperature",
                displayName: "ОЖ"
            )
        ),
        OBDPIDMetadata(
            id: .vehicleSpeed,
            standard: OBDStandardDefinition(
                service: 0x01,
                pid: 0x0D,
                payloadByteCount: 1,
                unit: "km/h",
                minimum: 0,
                maximum: 255,
                formula: "A",
                specification: "SAE J1979 / ISO 15031-5 Appendix B"
            ),
            technical: OBDTechnicalMetadata(
                identifier: "obd.mode01.pid0D",
                command: OBDCommand.speed.rawValue,
                valueKind: .integer,
                decoderStatus: .implemented("obd.decoder.mode01.pid0D")
            ),
            presentation: OBDPresentationMetadata(
                technicalName: "Vehicle speed",
                displayName: "Скорость"
            )
        )
    ]

    static var implemented: [OBDPIDMetadata] {
        all.filter(\.isFullyImplemented)
    }

    static func metadata(for id: OBDParameterID) -> OBDPIDMetadata? {
        all.first { $0.id == id }
    }

    static func metadata(command: String) -> OBDPIDMetadata? {
        all.first { $0.technical.command == command }
    }

    static func metadata(service: UInt8, pid: UInt8) -> OBDPIDMetadata? {
        all.first { $0.standard.service == service && $0.standard.pid == pid }
    }
}
