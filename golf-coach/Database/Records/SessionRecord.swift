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
    var isFavorite: Bool
    var note: String?

    init(
        id: String,
        userId: String,
        videoPath: String,
        club: String,
        analysisJSON: String,
        poseMetricsJSON: String,
        createdAt: Date,
        isFavorite: Bool = false,
        note: String? = nil
    ) {
        self.id = id
        self.userId = userId
        self.videoPath = videoPath
        self.club = club
        self.analysisJSON = analysisJSON
        self.poseMetricsJSON = poseMetricsJSON
        self.createdAt = createdAt
        self.isFavorite = isFavorite
        self.note = note
    }

    enum Columns {
        static let id = Column(CodingKeys.id)
        static let userId = Column(CodingKeys.userId)
        static let videoPath = Column(CodingKeys.videoPath)
        static let club = Column(CodingKeys.club)
        static let analysisJSON = Column(CodingKeys.analysisJSON)
        static let poseMetricsJSON = Column(CodingKeys.poseMetricsJSON)
        static let createdAt = Column(CodingKeys.createdAt)
        static let isFavorite = Column(CodingKeys.isFavorite)
        static let note = Column(CodingKeys.note)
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
            createdAt: createdAt,
            isFavorite: isFavorite,
            note: note
        )
    }
}
