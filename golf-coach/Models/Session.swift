import Foundation

struct Session: Identifiable, Hashable, Sendable {
    let id: String
    let userId: String
    let videoPath: String
    let club: String
    let analysis: SwingAnalysis
    let poseMetrics: PoseMetrics
    let createdAt: Date
}
