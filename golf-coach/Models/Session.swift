import Foundation

struct Session: Identifiable, Hashable, Sendable {
    let id: String
    let userId: String
    let videoPath: String
    let club: String
    let analysis: SwingAnalysis
    let poseMetrics: PoseMetrics
    let createdAt: Date
    var isFavorite: Bool
    var note: String?

    init(
        id: String,
        userId: String,
        videoPath: String,
        club: String,
        analysis: SwingAnalysis,
        poseMetrics: PoseMetrics,
        createdAt: Date,
        isFavorite: Bool = false,
        note: String? = nil
    ) {
        self.id = id
        self.userId = userId
        self.videoPath = videoPath
        self.club = club
        self.analysis = analysis
        self.poseMetrics = poseMetrics
        self.createdAt = createdAt
        self.isFavorite = isFavorite
        self.note = note
    }

    func videoFileURL() -> URL? {
        guard !videoPath.isEmpty else { return nil }
        guard let docs = try? FileManager.default.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        ) else { return nil }
        let url = docs.appendingPathComponent("sessions").appendingPathComponent(videoPath)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}
