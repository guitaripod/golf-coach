import Combine
import Foundation

@MainActor
final class ProgressViewModel {
    enum TimeRange: String, CaseIterable, Sendable {
        case last7, last30, last90, allTime

        var title: String {
            switch self {
            case .last7: "Last 7 days"
            case .last30: "Last 30 days"
            case .last90: "Last 90 days"
            case .allTime: "All time"
            }
        }

        var systemImage: String {
            switch self {
            case .last7: "calendar"
            case .last30: "calendar.badge.clock"
            case .last90: "calendar.badge.clock"
            case .allTime: "infinity"
            }
        }

        var days: Int? {
            switch self {
            case .last7: 7
            case .last30: 30
            case .last90: 90
            case .allTime: nil
            }
        }
    }

    let insightsPublisher = CurrentValueSubject<ProgressInsights?, Never>(nil)
    let clubsPublisher = CurrentValueSubject<[String], Never>([])
    let clubPublisher = CurrentValueSubject<String?, Never>(nil)
    let timeRangePublisher: CurrentValueSubject<TimeRange, Never>
    let errorPublisher = PassthroughSubject<String, Never>()
    let hasAnyDataPublisher = CurrentValueSubject<Bool, Never>(false)

    private let database: DatabaseManager
    private let auth: any AuthProviding
    private var sessions: [Session] = []
    private let timeRangePreferenceKey = "progress.timeRange"
    private let clubPreferenceKey = "progress.club"

    init(database: DatabaseManager = .shared, auth: any AuthProviding = AuthService.shared) {
        self.database = database
        self.auth = auth
        let savedRange = UserDefaults.standard.string(forKey: timeRangePreferenceKey)
            .flatMap(TimeRange.init(rawValue:)) ?? .last30
        self.timeRangePublisher = CurrentValueSubject(savedRange)
        if let savedClub = UserDefaults.standard.string(forKey: clubPreferenceKey), !savedClub.isEmpty {
            self.clubPublisher.send(savedClub)
        }
    }

    func reload() {
        guard let userId = auth.currentUser?.id else {
            sessions = []
            clubsPublisher.send([])
            hasAnyDataPublisher.send(false)
            insightsPublisher.send(nil)
            return
        }
        do {
            let records = try database.fetchSessions(userId: userId)
            sessions = records.compactMap { try? $0.toSession() }
            let clubs = Array(Set(sessions.map { $0.club.capitalized })).sorted()
            clubsPublisher.send(clubs)
            hasAnyDataPublisher.send(!sessions.isEmpty)
            if let current = clubPublisher.value, !clubs.contains(current) {
                clubPublisher.send(nil)
            }
            recomputeInsights()
        } catch {
            AppLogger.error("progress reload failed: \(error)", category: .library)
            errorPublisher.send(String(describing: error))
        }
    }

    func setClub(_ club: String?) {
        clubPublisher.send(club)
        if let club {
            UserDefaults.standard.set(club, forKey: clubPreferenceKey)
        } else {
            UserDefaults.standard.removeObject(forKey: clubPreferenceKey)
        }
        recomputeInsights()
    }

    func setTimeRange(_ range: TimeRange) {
        timeRangePublisher.send(range)
        UserDefaults.standard.set(range.rawValue, forKey: timeRangePreferenceKey)
        recomputeInsights()
    }

    private func recomputeInsights() {
        let scoped = scopedSessions()
        let insights = compute(from: scoped)
        insightsPublisher.send(insights)
    }

    private func scopedSessions() -> [Session] {
        var filtered = sessions
        if let club = clubPublisher.value {
            filtered = filtered.filter { $0.club.caseInsensitiveCompare(club) == .orderedSame }
        }
        if let days = timeRangePublisher.value.days {
            let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
            filtered = filtered.filter { $0.createdAt >= cutoff }
        }
        return filtered
    }

    private func compute(from scoped: [Session]) -> ProgressInsights? {
        guard !scoped.isEmpty else { return nil }
        let sortedByDate = scoped.sorted { $0.createdAt < $1.createdAt }

        let grades = scoped.map(\.analysis.overallGrade)
        let bestGrade = grades.min()
        let avgOrder = Double(grades.map(\.sortOrder).reduce(0, +)) / Double(grades.count)
        let avgGrade = Grade.allCases.min {
            abs(Double($0.sortOrder) - avgOrder) < abs(Double($1.sortOrder) - avgOrder)
        }

        let cal = Calendar.current
        let now = Date()
        let weekAgo = cal.date(byAdding: .day, value: -7, to: now) ?? now
        let prevWeekAgo = cal.date(byAdding: .day, value: -14, to: now) ?? now
        let thisWeek = scoped.filter { $0.createdAt >= weekAgo }.count
        let lastWeek = scoped.filter { $0.createdAt >= prevWeekAgo && $0.createdAt < weekAgo }.count
        let weekDelta = thisWeek - lastWeek

        let trendPoints = sortedByDate.map { session in
            ProgressInsights.TrendPoint(
                id: session.id,
                date: session.createdAt,
                grade: session.analysis.overallGrade
            )
        }

        var phaseSums: [SwingPhase: (sum: Int, count: Int)] = [:]
        for session in scoped {
            for phase in session.analysis.phases {
                let existing = phaseSums[phase.phase] ?? (0, 0)
                phaseSums[phase.phase] = (existing.sum + phase.grade.sortOrder, existing.count + 1)
            }
        }
        let bestOrder = 0.0
        let worstOrder = Double(Grade.f.sortOrder)
        let phaseAvgs: [ProgressInsights.PhaseAverage] = SwingPhase.allCases.compactMap { phase in
            guard let entry = phaseSums[phase], entry.count > 0 else { return nil }
            let avgOrderForPhase = Double(entry.sum) / Double(entry.count)
            let normalized = 1.0 - (avgOrderForPhase - bestOrder) / (worstOrder - bestOrder)
            let nearest = Grade.allCases.min {
                abs(Double($0.sortOrder) - avgOrderForPhase) < abs(Double($1.sortOrder) - avgOrderForPhase)
            } ?? .c
            return ProgressInsights.PhaseAverage(
                phase: phase,
                avgGrade: nearest,
                normalized: max(0, min(1, normalized)),
                count: entry.count
            )
        }.sorted { $0.phase.canonicalOrder < $1.phase.canonicalOrder }

        let recent = Array(sortedByDate.suffix(5))
        let priorityCounts = recent.reduce(into: [SwingPhase: Int]()) { dict, session in
            dict[session.analysis.topPriority.phase, default: 0] += 1
        }
        let dominantEntry = priorityCounts.max { $0.value < $1.value }
        let dominantPriority: ProgressInsights.PrioritySummary?
        if let entry = dominantEntry, entry.value >= 2 {
            let latest = recent.reversed().first { $0.analysis.topPriority.phase == entry.key }
            dominantPriority = ProgressInsights.PrioritySummary(
                phase: entry.key,
                countInRecent: entry.value,
                totalRecent: recent.count,
                suggestedFault: latest?.analysis.topPriority.fault ?? "",
                suggestedDrill: latest?.analysis.topPriority.drill ?? ""
            )
        } else {
            dominantPriority = nil
        }

        let metricMovements = computeMetricMovements(sortedByDate: sortedByDate)

        let clubCounts = scoped.reduce(into: [String: Int]()) { dict, s in
            dict[s.club.capitalized, default: 0] += 1
        }
        let mostPlayedClub = clubCounts.max { $0.value < $1.value }?.key

        return ProgressInsights(
            sessionCount: scoped.count,
            avgGrade: avgGrade,
            bestGrade: bestGrade,
            weekDelta: weekDelta,
            trendByDate: trendPoints,
            phaseAvgs: phaseAvgs,
            dominantPriority: dominantPriority,
            metricMovements: metricMovements,
            mostPlayedClub: mostPlayedClub
        )
    }

    private func computeMetricMovements(sortedByDate: [Session]) -> [ProgressInsights.MetricMovement] {
        guard sortedByDate.count >= 3 else { return [] }
        let midIndex = sortedByDate.count / 2
        let earlier = Array(sortedByDate.prefix(midIndex))
        let later = Array(sortedByDate.suffix(sortedByDate.count - midIndex))

        let movements: [(title: String, current: Double, prior: Double, format: (Double) -> String, ideal: String?, betterIsHigher: Bool, deltaUnit: String)] = [
            (
                title: "Shoulder turn",
                current: avgFloat(\.shoulderTurnDeg, in: later),
                prior: avgFloat(\.shoulderTurnDeg, in: earlier),
                format: { "\(Int($0.rounded()))°" },
                ideal: "ideal 85–95°",
                betterIsHigher: true,
                deltaUnit: "°"
            ),
            (
                title: "Hip turn",
                current: avgFloat(\.hipTurnDeg, in: later),
                prior: avgFloat(\.hipTurnDeg, in: earlier),
                format: { "\(Int($0.rounded()))°" },
                ideal: "ideal 40–55°",
                betterIsHigher: true,
                deltaUnit: "°"
            ),
            (
                title: "Tempo",
                current: avgInt(\.tempoMs, in: later),
                prior: avgInt(\.tempoMs, in: earlier),
                format: { "\(Int($0.rounded())) ms" },
                ideal: nil,
                betterIsHigher: false,
                deltaUnit: "ms"
            ),
            (
                title: "Peak wrist speed",
                current: avgFloat(\.peakWristSpeedMps, in: later),
                prior: avgFloat(\.peakWristSpeedMps, in: earlier),
                format: { String(format: "%.1f m/s", $0) },
                ideal: "tour ~32+",
                betterIsHigher: true,
                deltaUnit: " m/s"
            ),
        ]

        return movements.compactMap { spec in
            guard spec.current > 0 else { return nil }
            let delta = spec.current - spec.prior
            let absDelta = abs(delta)
            let trend: ProgressInsights.MetricMovement.Trend
            let isMaterial = absDelta > materialDelta(for: spec.deltaUnit)
            if spec.prior <= 0 {
                trend = .none
            } else if !isMaterial {
                trend = .steady
            } else if spec.betterIsHigher {
                trend = delta > 0 ? .up : .down
            } else {
                trend = delta < 0 ? .up : .down
            }
            let trendText: String
            switch trend {
            case .up, .down:
                let sign = delta >= 0 ? "+" : "−"
                let magnitude = absDelta >= 1 ? String(format: "%.0f", absDelta) : String(format: "%.1f", absDelta)
                trendText = "\(sign)\(magnitude)\(spec.deltaUnit)"
            case .steady:
                trendText = "steady"
            case .none:
                trendText = ""
            }
            return ProgressInsights.MetricMovement(
                id: spec.title,
                title: spec.title,
                valueText: spec.format(spec.current),
                ideal: spec.ideal,
                trend: trend,
                trendText: trendText
            )
        }
    }

    private func avgFloat(_ keyPath: KeyPath<PoseMetrics, Float>, in sessions: [Session]) -> Double {
        let values = sessions.map { Double($0.poseMetrics[keyPath: keyPath]) }.filter { $0 > 0 }
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    private func avgInt(_ keyPath: KeyPath<PoseMetrics, Int>, in sessions: [Session]) -> Double {
        let values = sessions.map { Double($0.poseMetrics[keyPath: keyPath]) }.filter { $0 > 0 }
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    private func materialDelta(for unit: String) -> Double {
        switch unit {
        case "°": 2.0
        case "ms": 30.0
        case " m/s": 0.5
        default: 1.0
        }
    }
}
