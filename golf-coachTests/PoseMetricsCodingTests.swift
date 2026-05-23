import Foundation
import Testing
@testable import golf_coach

@Suite("PoseMetrics coding")
struct PoseMetricsCodingTests {
    @Test func roundTripsThroughJSON() throws {
        let original = PoseMetrics(
            tempoMs: 1600,
            backswingDownswingRatio: 3.0,
            shoulderTurnDeg: 92,
            hipTurnDeg: 42,
            headSwayCm: 1.8,
            planeDeg: 54
        )
        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(PoseMetrics.self, from: encoded)
        #expect(decoded == original)
    }

    @Test func zeroHasZeroEverywhere() {
        let zero = PoseMetrics.zero
        #expect(zero.tempoMs == 0)
        #expect(zero.backswingDownswingRatio == 0)
        #expect(zero.shoulderTurnDeg == 0)
        #expect(zero.hipTurnDeg == 0)
        #expect(zero.headSwayCm == 0)
        #expect(zero.planeDeg == 0)
    }
}
