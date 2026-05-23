import Foundation

struct SwingAnalysis: Codable, Hashable, Sendable {
    let overallGrade: Grade
    let club: String
    let summary: String
    let phases: [Phase]
    let topPriority: TopPriority

    struct Phase: Codable, Hashable, Sendable, Identifiable {
        let phase: SwingPhase
        let grade: Grade
        let note: String
        let keyFrameMs: Int

        var id: SwingPhase { phase }

        enum CodingKeys: String, CodingKey {
            case phase, grade, note
            case keyFrameMs = "key_frame_ms"
        }
    }

    struct TopPriority: Codable, Hashable, Sendable {
        let phase: SwingPhase
        let fault: String
        let drill: String
    }

    enum CodingKeys: String, CodingKey {
        case overallGrade = "overall_grade"
        case club, summary, phases
        case topPriority = "top_priority"
    }
}

enum SwingPhase: String, Codable, CaseIterable, Sendable {
    case address = "Address"
    case takeaway = "Takeaway"
    case top = "Top"
    case down = "Down"
    case impact = "Impact"
    case finish = "Finish"

    var displayName: String { rawValue }

    var canonicalOrder: Int {
        switch self {
        case .address: 0
        case .takeaway: 1
        case .top: 2
        case .down: 3
        case .impact: 4
        case .finish: 5
        }
    }
}
