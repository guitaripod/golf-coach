import Foundation
import GRDB

struct SessionRecord: Codable, FetchableRecord, MutablePersistableRecord, Identifiable, Sendable {
    static let databaseTableName = "sessions"

    var id: String
    var userId: String
    var videoPath: String
    var club: String
    var analysisJSON: String
    var poseMetricsJSON: String
    var createdAt: Date

    enum Columns {
        static let id = Column(CodingKeys.id)
        static let userId = Column(CodingKeys.userId)
        static let videoPath = Column(CodingKeys.videoPath)
        static let club = Column(CodingKeys.club)
        static let analysisJSON = Column(CodingKeys.analysisJSON)
        static let poseMetricsJSON = Column(CodingKeys.poseMetricsJSON)
        static let createdAt = Column(CodingKeys.createdAt)
    }

    func toSession() throws -> Session {
        let decoder = JSONDecoder()
        let analysis = try decoder.decode(SwingAnalysis.self, from: Data(analysisJSON.utf8))
        let metrics = try decoder.decode(PoseMetrics.self, from: Data(poseMetricsJSON.utf8))
        return Session(
            id: id,
            userId: userId,
            videoPath: videoPath,
            club: club,
            analysis: analysis,
            poseMetrics: metrics,
            createdAt: createdAt
        )
    }
}
