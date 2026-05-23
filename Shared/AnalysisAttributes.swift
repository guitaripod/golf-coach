import ActivityKit
import Foundation

struct AnalysisAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var stage: String
        var progress: Double
        var note: String
    }

    var club: String
}
