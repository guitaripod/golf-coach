import Foundation

struct ProgressInsights: Sendable, Equatable {
    let sessionCount: Int
    let avgGrade: Grade?
    let bestGrade: Grade?
    let weekDelta: Int
    let trendByDate: [TrendPoint]
    let phaseAvgs: [PhaseAverage]
    let dominantPriority: PrioritySummary?
    let metricMovements: [MetricMovement]
    let mostPlayedClub: String?

    struct TrendPoint: Sendable, Equatable, Identifiable {
        let id: String
        let date: Date
        let grade: Grade

        var gradeValue: Double {
            Double(Grade.f.sortOrder - grade.sortOrder)
        }
    }

    struct PhaseAverage: Sendable, Equatable, Identifiable {
        let phase: SwingPhase
        let avgGrade: Grade
        let normalized: Double
        let count: Int
        var id: SwingPhase { phase }
    }

    struct PrioritySummary: Sendable, Equatable {
        let phase: SwingPhase
        let countInRecent: Int
        let totalRecent: Int
        let suggestedFault: String
        let suggestedDrill: String
    }

    struct MetricMovement: Sendable, Equatable, Identifiable {
        let id: String
        let title: String
        let valueText: String
        let ideal: String?
        let trend: Trend
        let trendText: String

        enum Trend: Sendable, Equatable {
            case up, down, steady, none

            var symbolName: String {
                switch self {
                case .up: "arrow.up.right"
                case .down: "arrow.down.right"
                case .steady: "arrow.right"
                case .none: "minus"
                }
            }
        }
    }
}
