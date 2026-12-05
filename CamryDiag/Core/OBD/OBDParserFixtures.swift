import Foundation
@testable import CamryDiag

enum OBDParserFixtures {
    struct ByteCase: Sendable {
        let name: String
        let response: String
        let expected: Result<[UInt8], OBDParseError>
    }

    struct DTCCase: Sendable {
        let name: String
        let response: String
        let expected: Result<[String], OBDParseError>
    }

    struct PIDCase: Sendable {
        let name: String
        let response: String
        let expected: Double?
    }

    struct ValueCase: Sendable {
        let name: String
        let response: String
        let expected: Int?
    }

    struct FrameCase: Sendable {
        let name: String
        let frame: String
        let command: String?
        let expected: ELMFrameClassification
    }

    struct FramingCase: Sendable {
        let name: String
        let chunks: [String]
        let sequence: UInt64
        let activeSequence: UInt64
        let expectedFrames: [ELMExtractedFrame]
        let expectedTail: String
    }

    struct LimitCase: Sendable {
        let name: String
        let currentBytes: Int
        let chunkBytes: Int
        let limit: Int
        let expected: Bool
    }

    struct PIDBitmapCase: Sendable {
        let name: String
        let response: String
        let range: OBDPIDRange
        let expected: Result<OBDPIDBitmap, OBDPIDBitmapError>
    }

    enum FixtureError: Error, LocalizedError, Sendable {
        case mismatch(String, String, String)

        var errorDescription: String? {
            switch self {
            case .mismatch(let name, let actual, let expected):
                return "\(name): actual \(actual), expected \(expected)"
            }
        }
    }

    static let byteCases: [ByteCase] = [
        ByteCase(
            name: "compact hex",
            response: "410C1AF8>",
            expected: .success([0x41, 0x0C, 0x1A, 0xF8])
        ),
        ByteCase(
            name: "spaced hex",
            response: "41 0C 1A F8>",
            expected: .success([0x41, 0x0C, 0x1A, 0xF8])
        ),
        ByteCase(
            name: "CRLF hex",
            response: "41 0C 1A F8\r\n>",
            expected: .success([0x41, 0x0C, 0x1A, 0xF8])
        ),
        ByteCase(
            name: "SEARCHING prefix",
            response: "SEARCHING...\r\n410C1AF8>",
            expected: .success([0x41, 0x0C, 0x1A, 0xF8])
        ),
        ByteCase(
            name: "invalid hex",
            response: "41 0G 1A F8>",
            expected: .failure(.invalidHex)
        ),
        ByteCase(
            name: "odd compact hex",
            response: "410C1AF>",
            expected: .failure(.invalidHex)
        ),
        ByteCase(
            name: "two responses",
            response: "410C1AF8>\r\n410D3C>",
            expected: .failure(.multipleResponses)
        ),
        ByteCase(
            name: "no data",
            response: "NO DATA>",
            expected: .failure(.noData)
        )
    ]

    static let dtcCases: [DTCCase] = [
        DTCCase(
            name: "zero DTC compact",
            response: "4300000000000000>",
            expected: .success([])
        ),
        DTCCase(
            name: "one DTC compact",
            response: "4301013300000000>",
            expected: .success(["P0133"])
        ),
        DTCCase(
            name: "two DTC compact",
            response: "4302013304200000>",
            expected: .success(["P0133", "P0420"])
        ),
        DTCCase(
            name: "two DTC spaced CRLF",
            response: "43 02 01 33 04 20 00 00\r\n>",
            expected: .success(["P0133", "P0420"])
        ),
        DTCCase(
            name: "counter larger than payload",
            response: "4303013304200000>",
            expected: .failure(.dtcCountMismatch(expected: 3, actual: 2))
        ),
        DTCCase(
            name: "zero counter with nonzero payload",
            response: "4300000133000000>",
            expected: .failure(.dtcCountMismatch(expected: 0, actual: 2))
        ),
        DTCCase(
            name: "malformed odd payload",
            response: "430101330000000>",
            expected: .failure(.invalidHex)
        ),
        DTCCase(
            name: "odd padding after declared DTC",
            response: "43 01 01 33 00 00 00 00 01>",
            expected: .failure(.incompleteResponse)
        ),
        DTCCase(
            name: "negative response",
            response: "7F0311>",
            expected: .failure(.negativeResponse)
        ),
        DTCCase(
            name: "multiple ECU responses",
            response: "4301013300000000>\r\n4301042000000000>",
            expected: .failure(.multipleResponses)
        ),
        DTCCase(
            name: "adapter error",
            response: "CAN ERROR>",
            expected: .failure(.adapterError("CAN ERROR"))
        )
    ]

    static let pidCases: [PIDCase] = [
        PIDCase(name: "RPM compact hex", response: "410C1AF8>", expected: 1726),
        PIDCase(name: "RPM spaced hex", response: "41 0C 1A F8>", expected: 1726),
        PIDCase(name: "RPM CRLF hex", response: "41 0C 1A F8\r\n>", expected: 1726),
        PIDCase(name: "RPM incomplete", response: "41 0C>", expected: nil),
        PIDCase(name: "RPM negative response", response: "7F0111>", expected: nil),
        PIDCase(name: "RPM with header rejected", response: "7E806410C1AF8>", expected: nil),
        PIDCase(name: "RPM two responses rejected", response: "410C1AF8>\r\n410C0000>", expected: nil)
    ]

    static let coolantCases: [ValueCase] = [
        ValueCase(name: "coolant compact hex", response: "410538>", expected: 16),
        ValueCase(name: "coolant spaced hex", response: "41 05 38>", expected: 16),
        ValueCase(name: "coolant incomplete", response: "4105>", expected: nil),
        ValueCase(name: "coolant wrong PID", response: "410D38>", expected: nil)
    ]

    static let speedCases: [ValueCase] = [
        ValueCase(name: "speed compact hex", response: "410D3C>", expected: 60),
        ValueCase(name: "speed spaced hex", response: "41 0D 3C>", expected: 60),
        ValueCase(name: "speed incomplete", response: "410D>", expected: nil),
        ValueCase(name: "speed wrong PID", response: "41053C>", expected: nil)
    ]

    static let frameCases: [FrameCase] = [
        FrameCase(name: "completed response", frame: "410C1AF8>", command: "010C", expected: .completedResponse("410C1AF8>")),
        FrameCase(name: "echo before response", frame: "010C\r410C1AF8>", command: "010C", expected: .completedResponse("410C1AF8>")),
        FrameCase(name: "SEARCHING before response", frame: "SEARCHING...\r410C1AF8>", command: "010C", expected: .completedResponse("410C1AF8>")),
        FrameCase(name: "BUS INIT OK before response", frame: "BUS INIT: ...OK\r410C1AF8>", command: "010C", expected: .completedResponse("410C1AF8>")),
        FrameCase(name: "BUS INIT OK only", frame: "BUS INIT: ...OK>", command: "010C", expected: .busInitOK),
        FrameCase(name: "empty response", frame: ">", command: "010C", expected: .emptyResponse),
        FrameCase(name: "echo only", frame: "010C>", command: "010C", expected: .echo),
        FrameCase(name: "SEARCHING only", frame: "SEARCHING...>", command: "010C", expected: .searching),
        FrameCase(name: "NO DATA", frame: "NO DATA>", command: "010C", expected: .noData),
        FrameCase(name: "STOPPED", frame: "STOPPED>", command: "010C", expected: .adapterError("STOPPED")),
        FrameCase(name: "UNABLE TO CONNECT", frame: "UNABLE TO CONNECT>", command: "010C", expected: .adapterError("UNABLE TO CONNECT")),
        FrameCase(name: "CAN ERROR", frame: "CAN ERROR>", command: "010C", expected: .adapterError("CAN ERROR")),
        FrameCase(name: "BUS ERROR", frame: "BUS ERROR>", command: "010C", expected: .adapterError("BUS ERROR")),
        FrameCase(name: "BUFFER FULL", frame: "BUFFER FULL>", command: "010C", expected: .adapterError("BUFFER FULL")),
        FrameCase(name: "DATA ERROR", frame: "DATA ERROR>", command: "010C", expected: .adapterError("DATA ERROR")),
        FrameCase(name: "BUS INIT ERROR", frame: "BUS INIT: ...ERROR>", command: "010C", expected: .adapterError("BUS INIT: ...ERROR")),
        FrameCase(name: "unknown command error", frame: "?>", command: "010C", expected: .adapterError("?")),
        FrameCase(name: "ERR code", frame: "ERR94>", command: "010C", expected: .adapterError("ERR94")),
        FrameCase(name: "unknown message", frame: "WAT>", command: "010C", expected: .unexpected("WAT>")),
        FrameCase(name: "incomplete response", frame: "410C1A", command: "010C", expected: .incompleteResponse),
        FrameCase(name: "adapter reset info", frame: "ELM327 v1.5>", command: "ATZ", expected: .adapterInfo("ELM327 v1.5>")),
        FrameCase(name: "adapter OK", frame: "OK>", command: "ATE0", expected: .adapterInfo("OK>")),
        FrameCase(name: "adapter protocol info", frame: "ISO 15765-4 CAN>", command: "ATDP", expected: .adapterInfo("ISO 15765-4 CAN>")),
        FrameCase(name: "unexpected AT text", frame: "WAT>", command: "ATI", expected: .unexpected("WAT>")),
        FrameCase(name: "negative response", frame: "7F0111>", command: "010C", expected: .negativeResponse("7F0111>")),
        FrameCase(name: "multiple hex lines", frame: "410C1AF8\r410D3C>", command: "010C", expected: .multipleResponses)
    ]

    static let framingCases: [FramingCase] = [
        FramingCase(
            name: "one TCP packet",
            chunks: ["410C1AF8>"],
            sequence: 1,
            activeSequence: 1,
            expectedFrames: [ELMExtractedFrame(sequence: 1, text: "410C1AF8>", isActive: true)],
            expectedTail: ""
        ),
        FramingCase(
            name: "fragmented packet",
            chunks: ["410C1A", "F8>"],
            sequence: 1,
            activeSequence: 1,
            expectedFrames: [ELMExtractedFrame(sequence: 1, text: "410C1AF8>", isActive: true)],
            expectedTail: ""
        ),
        FramingCase(
            name: "multiple responses in one packet",
            chunks: ["410C1AF8>410D3C>"],
            sequence: 1,
            activeSequence: 1,
            expectedFrames: [
                ELMExtractedFrame(sequence: 1, text: "410C1AF8>", isActive: true),
                ELMExtractedFrame(sequence: 1, text: "410D3C>", isActive: true)
            ],
            expectedTail: ""
        ),
        FramingCase(
            name: "suffix after first prompt",
            chunks: ["410C1AF8>41"],
            sequence: 1,
            activeSequence: 1,
            expectedFrames: [ELMExtractedFrame(sequence: 1, text: "410C1AF8>", isActive: true)],
            expectedTail: "41"
        ),
        FramingCase(
            name: "incomplete answer",
            chunks: ["410C1A"],
            sequence: 1,
            activeSequence: 1,
            expectedFrames: [],
            expectedTail: "410C1A"
        ),
        FramingCase(
            name: "stale data after reconnect",
            chunks: ["410C1AF8>"],
            sequence: 1,
            activeSequence: 2,
            expectedFrames: [ELMExtractedFrame(sequence: 1, text: "410C1AF8>", isActive: false)],
            expectedTail: ""
        ),
        FramingCase(
            name: "data outside active sequence",
            chunks: ["410D3C>"],
            sequence: 3,
            activeSequence: 2,
            expectedFrames: [ELMExtractedFrame(sequence: 3, text: "410D3C>", isActive: false)],
            expectedTail: ""
        )
    ]

    static let limitCases: [LimitCase] = [
        LimitCase(name: "within limit", currentBytes: 9, chunkBytes: 1, limit: 10, expected: false),
        LimitCase(name: "oversized buffer", currentBytes: 9, chunkBytes: 2, limit: 10, expected: true)
    ]

    static let pidBitmapCases: [PIDBitmapCase] = [
        PIDBitmapCase(
            name: "range 00 standard bitmap",
            response: "4100BE1FA813>",
            range: .range00,
            expected: .success(
                OBDPIDBitmap(
                    range: .range00,
                    bytes: [0x41, 0x00, 0xBE, 0x1F, 0xA8, 0x13],
                    supportedPIDs: [0x01, 0x03, 0x04, 0x05, 0x06, 0x07, 0x0C, 0x0D, 0x0E, 0x0F, 0x10, 0x11, 0x13, 0x15, 0x1C, 0x1F, 0x20],
                    hasNextRange: true
                )
            )
        ),
        PIDBitmapCase(
            name: "range 00 stage 4.1 bitmap",
            response: "4100BE3EA813>",
            range: .range00,
            expected: .success(
                OBDPIDBitmap(
                    range: .range00,
                    bytes: [0x41, 0x00, 0xBE, 0x3E, 0xA8, 0x13],
                    supportedPIDs: [0x01, 0x03, 0x04, 0x05, 0x06, 0x07, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x11, 0x13, 0x15, 0x1C, 0x1F, 0x20],
                    hasNextRange: true
                )
            )
        ),
        PIDBitmapCase(
            name: "range 20 with continuation",
            response: "412020000001>",
            range: .range20,
            expected: .success(
                OBDPIDBitmap(
                    range: .range20,
                    bytes: [0x41, 0x20, 0x20, 0x00, 0x00, 0x01],
                    supportedPIDs: [0x23, 0x40],
                    hasNextRange: true
                )
            )
        ),
        PIDBitmapCase(
            name: "range 40 without continuation",
            response: "414040000000>",
            range: .range40,
            expected: .success(
                OBDPIDBitmap(
                    range: .range40,
                    bytes: [0x41, 0x40, 0x40, 0x00, 0x00, 0x00],
                    supportedPIDs: [0x42],
                    hasNextRange: false
                )
            )
        ),
        PIDBitmapCase(
            name: "range 60 with continuation",
            response: "416000000001>",
            range: .range60,
            expected: .success(
                OBDPIDBitmap(
                    range: .range60,
                    bytes: [0x41, 0x60, 0x00, 0x00, 0x00, 0x01],
                    supportedPIDs: [0x80],
                    hasNextRange: true
                )
            )
        ),
        PIDBitmapCase(
            name: "range 80 with continuation",
            response: "418000000001>",
            range: .range80,
            expected: .success(
                OBDPIDBitmap(
                    range: .range80,
                    bytes: [0x41, 0x80, 0x00, 0x00, 0x00, 0x01],
                    supportedPIDs: [0xA0],
                    hasNextRange: true
                )
            )
        ),
        PIDBitmapCase(
            name: "range A0 with continuation",
            response: "41A000000001>",
            range: .rangeA0,
            expected: .success(
                OBDPIDBitmap(
                    range: .rangeA0,
                    bytes: [0x41, 0xA0, 0x00, 0x00, 0x00, 0x01],
                    supportedPIDs: [0xC0],
                    hasNextRange: true
                )
            )
        ),
        PIDBitmapCase(
            name: "range C0 with continuation",
            response: "41C000000001>",
            range: .rangeC0,
            expected: .success(
                OBDPIDBitmap(
                    range: .rangeC0,
                    bytes: [0x41, 0xC0, 0x00, 0x00, 0x00, 0x01],
                    supportedPIDs: [0xE0],
                    hasNextRange: true
                )
            )
        ),
        PIDBitmapCase(
            name: "range E0 all zero",
            response: "41E000000000>",
            range: .rangeE0,
            expected: .success(
                OBDPIDBitmap(
                    range: .rangeE0,
                    bytes: [0x41, 0xE0, 0x00, 0x00, 0x00, 0x00],
                    supportedPIDs: [],
                    hasNextRange: false
                )
            )
        ),
        PIDBitmapCase(
            name: "spaced range 00 bitmap",
            response: "41 00 BE 1F A8 13>",
            range: .range00,
            expected: .success(
                OBDPIDBitmap(
                    range: .range00,
                    bytes: [0x41, 0x00, 0xBE, 0x1F, 0xA8, 0x13],
                    supportedPIDs: [0x01, 0x03, 0x04, 0x05, 0x06, 0x07, 0x0C, 0x0D, 0x0E, 0x0F, 0x10, 0x11, 0x13, 0x15, 0x1C, 0x1F, 0x20],
                    hasNextRange: true
                )
            )
        ),
        PIDBitmapCase(
            name: "wrong response PID",
            response: "412000000000>",
            range: .range00,
            expected: .failure(.wrongPID(expected: 0x00, actual: 0x20))
        ),
        PIDBitmapCase(
            name: "truncated bitmap",
            response: "4100BE1FA8>",
            range: .range00,
            expected: .failure(.invalidLength(5))
        ),
        PIDBitmapCase(
            name: "oversized bitmap",
            response: "4100BE1FA81300>",
            range: .range00,
            expected: .failure(.invalidLength(7))
        ),
        PIDBitmapCase(
            name: "negative response",
            response: "7F0111>",
            range: .range00,
            expected: .failure(.negativeResponse)
        ),
        PIDBitmapCase(
            name: "no data",
            response: "NO DATA>",
            range: .range00,
            expected: .failure(.noData)
        ),
        PIDBitmapCase(
            name: "final range reserved bit",
            response: "41E000000001>",
            range: .rangeE0,
            expected: .failure(.reservedContinuationSet)
        ),
        PIDBitmapCase(
            name: "wrong mode",
            response: "4200BE1FA813>",
            range: .range00,
            expected: .failure(.wrongMode(actual: 0x42))
        )
    ]

    static func verify() throws {
        for fixture in byteCases {
            let actual: Result<[UInt8], OBDParseError>
            do {
                actual = .success(try OBDParser.responseBytes(from: fixture.response))
            } catch let error as OBDParseError {
                actual = .failure(error)
            } catch {
                actual = .failure(.adapterError("unexpected: \(error)"))
            }
            guard actual == fixture.expected else {
                throw FixtureError.mismatch(fixture.name, String(describing: actual), String(describing: fixture.expected))
            }
        }

        for fixture in dtcCases {
            let actual: Result<[String], OBDParseError>
            do {
                actual = .success(try OBDParser.parseDTCCodes(fixture.response))
            } catch let error as OBDParseError {
                actual = .failure(error)
            } catch {
                actual = .failure(.adapterError("unexpected: \(error)"))
            }
            guard actual == fixture.expected else {
                throw FixtureError.mismatch(fixture.name, String(describing: actual), String(describing: fixture.expected))
            }
        }

        for fixture in pidCases {
            let actual = OBDParser.parseRPM(fixture.response)
            guard actual == fixture.expected else {
                throw FixtureError.mismatch(fixture.name, String(describing: actual), String(describing: fixture.expected))
            }
        }

        for fixture in coolantCases {
            let actual = OBDParser.parseCoolant(fixture.response)
            guard actual == fixture.expected else {
                throw FixtureError.mismatch(fixture.name, String(describing: actual), String(describing: fixture.expected))
            }
        }

        for fixture in speedCases {
            let actual = OBDParser.parseSpeed(fixture.response)
            guard actual == fixture.expected else {
                throw FixtureError.mismatch(fixture.name, String(describing: actual), String(describing: fixture.expected))
            }
        }

        for fixture in frameCases {
            let actual = ELMFrameClassifier.classify(fixture.frame, command: fixture.command)
            guard actual == fixture.expected else {
                throw FixtureError.mismatch(fixture.name, String(describing: actual), String(describing: fixture.expected))
            }
        }

        for fixture in framingCases {
            var buffer = ""
            var frames: [ELMExtractedFrame] = []
            for chunk in fixture.chunks {
                ELMFraming.append(chunk, to: &buffer)
                frames += ELMFraming.extractFrames(
                    from: &buffer,
                    sequence: fixture.sequence,
                    activeSequence: fixture.activeSequence
                )
            }
            guard frames == fixture.expectedFrames, buffer == fixture.expectedTail else {
                throw FixtureError.mismatch(
                    fixture.name,
                    "frames \(frames), tail \(buffer)",
                    "frames \(fixture.expectedFrames), tail \(fixture.expectedTail)"
                )
            }
        }

        for fixture in limitCases {
            let actual = ELMFraming.exceedsLimit(
                currentBytes: fixture.currentBytes,
                chunkBytes: fixture.chunkBytes,
                limit: fixture.limit
            )
            guard actual == fixture.expected else {
                throw FixtureError.mismatch(fixture.name, String(describing: actual), String(describing: fixture.expected))
            }
        }

        for fixture in pidBitmapCases {
            let actual: Result<OBDPIDBitmap, OBDPIDBitmapError>
            do {
                actual = .success(try OBDParser.supportedPIDBitmap(fixture.response, for: fixture.range))
            } catch let error as OBDPIDBitmapError {
                actual = .failure(error)
            } catch {
                actual = .failure(.malformedResponse(String(describing: error)))
            }
            guard actual == fixture.expected else {
                throw FixtureError.mismatch(fixture.name, String(describing: actual), String(describing: fixture.expected))
            }
        }
    }
}
