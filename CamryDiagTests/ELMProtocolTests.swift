import XCTest
@testable import CamryDiag

final class ELMProtocolTests: XCTestCase {
    func testFrameClassificationFixtures() {
        for fixture in OBDParserFixtures.frameCases {
            let actual = ELMFrameClassifier.classify(fixture.frame, command: fixture.command)
            XCTAssertEqual(actual, fixture.expected, fixture.name)
        }
    }

    func testFragmentedResponseFixtures() {
        for fixture in OBDParserFixtures.framingCases {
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
            XCTAssertEqual(frames, fixture.expectedFrames, fixture.name)
            XCTAssertEqual(buffer, fixture.expectedTail, fixture.name)
        }
    }

    func testBufferLimitFixtures() {
        for fixture in OBDParserFixtures.limitCases {
            let actual = ELMFraming.exceedsLimit(
                currentBytes: fixture.currentBytes,
                chunkBytes: fixture.chunkBytes,
                limit: fixture.limit
            )
            XCTAssertEqual(actual, fixture.expected, fixture.name)
        }
    }
}
