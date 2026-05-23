import Foundation
import Testing
@testable import golf_coach

@Suite("SwingAnalysis decoding")
struct SwingAnalysisDecodingTests {
    @Test func decodesFixture() throws {
        let url = try #require(Bundle(for: TestBundleAnchor.self).url(forResource: "sample_analysis", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let analysis = try JSONDecoder().decode(SwingAnalysis.self, from: data)
        #expect(analysis.overallGrade == .bPlus)
        #expect(analysis.club == "7 iron")
        #expect(analysis.phases.count == 6)
        #expect(analysis.phases.map(\.phase) == [.address, .takeaway, .top, .down, .impact, .finish])
        #expect(analysis.topPriority.phase == .top)
        #expect(analysis.topPriority.fault.contains("Cupped"))
    }

    @Test func gradeOrderingMatchesExpectations() {
        #expect(Grade.aPlus < Grade.a)
        #expect(Grade.a < Grade.aMinus)
        #expect(Grade.aMinus < Grade.bPlus)
        #expect(Grade.f.sortOrder == 10)
        let tiers: [Grade.Tier] = [Grade.aPlus, Grade.b, Grade.cPlus, Grade.d].map(\.tier)
        #expect(tiers == [.excellent, .good, .needsWork, .poor])
    }
}

final class TestBundleAnchor {}
