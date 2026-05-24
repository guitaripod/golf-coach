import Combine
import Foundation
import UIKit

@MainActor
final class LibraryViewModel {
    typealias Snapshot = NSDiffableDataSourceSnapshot<LibrarySection, Session>

    enum SortMode: String, CaseIterable, Sendable {
        case newest, oldest, bestGrade, worstGrade, byClub

        var title: String {
            switch self {
            case .newest: "Newest first"
            case .oldest: "Oldest first"
            case .bestGrade: "Best grade"
            case .worstGrade: "Worst grade"
            case .byClub: "Group by club"
            }
        }

        var systemImage: String {
            switch self {
            case .newest: "arrow.down"
            case .oldest: "arrow.up"
            case .bestGrade: "star"
            case .worstGrade: "exclamationmark.triangle"
            case .byClub: "tag"
            }
        }
    }

    enum DateRange: String, CaseIterable, Sendable {
        case allTime, thisWeek, thisMonth

        var title: String {
            switch self {
            case .allTime: "All time"
            case .thisWeek: "This week"
            case .thisMonth: "This month"
            }
        }
    }

    struct Filter: Equatable, Sendable {
        var club: String?
        var favoritesOnly: Bool = false
        var gradeTier: Grade.Tier?
        var dateRange: DateRange = .allTime
        var notesOnly: Bool = false

        var isEmpty: Bool {
            club == nil && !favoritesOnly && gradeTier == nil && dateRange == .allTime && !notesOnly
        }

        var hasStructuredFilters: Bool {
            gradeTier != nil || dateRange != .allTime || notesOnly
        }
    }

    struct Stats: Equatable, Sendable {
        let total: Int
        let streakDays: Int
        let weekCount: Int
        let weekDelta: Int
        let avgGrade: Grade?
        let bestGrade: Grade?
        let recentGrades: [Grade]
        let mostPlayedClub: String?
    }

    let snapshotPublisher = PassthroughSubject<Snapshot, Never>()
    let statsPublisher = CurrentValueSubject<Stats?, Never>(nil)
    let clubsPublisher = CurrentValueSubject<[String], Never>([])
    let filterPublisher = CurrentValueSubject<Filter, Never>(Filter())
    let sortPublisher = CurrentValueSubject<SortMode, Never>(.newest)
    let errorPublisher = PassthroughSubject<String, Never>()

    private(set) var sessions: [Session] = []
    private(set) var visibleSessions: [Session] = []

    private let database: DatabaseManager
    private let auth: any AuthProviding
    private let sortPreferenceKey = "library.sort.mode"

    init(database: DatabaseManager = .shared, auth: any AuthProviding = AuthService.shared) {
        self.database = database
        self.auth = auth
        if let raw = UserDefaults.standard.string(forKey: sortPreferenceKey),
           let mode = SortMode(rawValue: raw) {
            sortPublisher.send(mode)
        }
    }

    func reload() {
        guard let userId = auth.currentUser?.id else {
            sessions = []
            visibleSessions = []
            clubsPublisher.send([])
            statsPublisher.send(nil)
            push()
            return
        }
        do {
            let records = try database.fetchSessions(userId: userId)
            sessions = records.compactMap { try? $0.toSession() }
            recomputeDerived()
            push()
        } catch {
            AppLogger.error("library reload failed: \(error)", category: .library)
            errorPublisher.send(String(describing: error))
        }
    }

    func session(withId id: String) -> Session? {
        sessions.first(where: { $0.id == id })
    }

    func setFilter(_ newValue: Filter) {
        filterPublisher.send(newValue)
        push()
    }

    func setSort(_ mode: SortMode) {
        sortPublisher.send(mode)
        UserDefaults.standard.set(mode.rawValue, forKey: sortPreferenceKey)
        push()
    }

    func toggleFavorite(sessionId: String) {
        guard let idx = sessions.firstIndex(where: { $0.id == sessionId }) else { return }
        let newValue = !sessions[idx].isFavorite
        var session = sessions[idx]
        session.isFavorite = newValue
        sessions[idx] = session
        do {
            try database.setFavorite(sessionId: sessionId, isFavorite: newValue)
        } catch {
            AppLogger.error("toggleFavorite failed: \(error)", category: .library)
            errorPublisher.send(String(describing: error))
            sessions[idx].isFavorite = !newValue
        }
        push()
    }

    func delete(sessionIds: [String]) {
        let ids = Set(sessionIds)
        let removed = sessions.filter { ids.contains($0.id) }
        do {
            try database.deleteSessions(ids: Array(ids))
            sessions.removeAll { ids.contains($0.id) }
            for s in removed {
                ThumbnailCache.shared.invalidate(sessionId: s.id)
                if let url = s.videoFileURL() {
                    try? FileManager.default.removeItem(at: url)
                }
            }
            recomputeDerived()
            push()
        } catch {
            AppLogger.error("delete sessions failed: \(error)", category: .library)
            errorPublisher.send(String(describing: error))
        }
    }

    private func recomputeDerived() {
        let allClubs = Array(Set(sessions.map { $0.club.capitalized })).sorted()
        clubsPublisher.send(allClubs)
        statsPublisher.send(computeStats())
    }

    private func computeStats() -> Stats? {
        guard !sessions.isEmpty else { return nil }

        let total = sessions.count
        let calendar = Calendar.current
        let uniqueDays = Set(sessions.map { calendar.startOfDay(for: $0.createdAt) })
        var day = calendar.startOfDay(for: Date())
        var streak = 0
        while uniqueDays.contains(day) {
            streak += 1
            guard let prior = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = prior
        }

        let now = Date()
        let weekStart = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        let prevWeekStart = calendar.date(byAdding: .day, value: -14, to: now) ?? now
        let thisWeek = sessions.filter { $0.createdAt >= weekStart }.count
        let lastWeek = sessions.filter { $0.createdAt >= prevWeekStart && $0.createdAt < weekStart }.count

        let bestGrade = sessions.map(\.analysis.overallGrade).min()
        let avgOrder = Double(sessions.map(\.analysis.overallGrade.sortOrder).reduce(0, +)) / Double(sessions.count)
        let avgGrade = Grade.allCases.min { abs(Double($0.sortOrder) - avgOrder) < abs(Double($1.sortOrder) - avgOrder) }

        let recentGrades = sessions
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(14)
            .map(\.analysis.overallGrade)
            .reversed()

        let clubCounts: [String: Int] = sessions.reduce(into: [:]) { dict, s in
            dict[s.club.capitalized, default: 0] += 1
        }
        let mostPlayedClub = clubCounts.max { lhs, rhs in
            if lhs.value != rhs.value { return lhs.value < rhs.value }
            return lhs.key > rhs.key
        }?.key

        return Stats(
            total: total,
            streakDays: streak,
            weekCount: thisWeek,
            weekDelta: thisWeek - lastWeek,
            avgGrade: avgGrade,
            bestGrade: bestGrade,
            recentGrades: Array(recentGrades),
            mostPlayedClub: mostPlayedClub
        )
    }

    private func push() {
        visibleSessions = applyFilter(sessions, filter: filterPublisher.value)
        let mode = sortPublisher.value
        var snapshot = Snapshot()
        let groups = groupSessions(visibleSessions, mode: mode)
        let orderedSections = groups.keys.sorted { $0.order < $1.order }
        snapshot.appendSections(orderedSections)
        for section in orderedSections {
            let items = groups[section] ?? []
            snapshot.appendItems(items, toSection: section)
        }
        snapshotPublisher.send(snapshot)
    }

    private func applyFilter(_ sessions: [Session], filter: Filter) -> [Session] {
        let earliestAllowed = earliestDate(for: filter.dateRange)
        return sessions.filter { session in
            if filter.favoritesOnly && !session.isFavorite { return false }
            if let club = filter.club, session.club.caseInsensitiveCompare(club) != .orderedSame { return false }
            if let tier = filter.gradeTier, session.analysis.overallGrade.tier != tier { return false }
            if filter.notesOnly && (session.note?.isEmpty ?? true) { return false }
            if let earliest = earliestAllowed, session.createdAt < earliest { return false }
            return true
        }
    }

    private func earliestDate(for range: DateRange) -> Date? {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        switch range {
        case .allTime: return nil
        case .thisWeek: return calendar.date(byAdding: .day, value: -7, to: start)
        case .thisMonth: return calendar.date(byAdding: .day, value: -30, to: start)
        }
    }

    private func groupSessions(_ sessions: [Session], mode: SortMode) -> [LibrarySection: [Session]] {
        switch mode {
        case .newest:
            return groupByDate(sessions, descending: true)
        case .oldest:
            return groupByDate(sessions, descending: false)
        case .bestGrade:
            return groupByGradeTier(sessions, descending: false)
        case .worstGrade:
            return groupByGradeTier(sessions, descending: true)
        case .byClub:
            return groupByClub(sessions)
        }
    }

    private func groupByDate(_ sessions: [Session], descending: Bool) -> [LibrarySection: [Session]] {
        let calendar = Calendar.current
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)
        let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday) ?? startOfToday
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: startOfToday) ?? startOfToday
        let monthAgo = calendar.date(byAdding: .day, value: -30, to: startOfToday) ?? startOfToday

        var buckets: [LibrarySection: [Session]] = [:]
        for session in sessions {
            let day = calendar.startOfDay(for: session.createdAt)
            let section: LibrarySection
            if day >= startOfToday {
                section = LibrarySection(id: "today", title: "Today", order: 0)
            } else if day >= startOfYesterday {
                section = LibrarySection(id: "yesterday", title: "Yesterday", order: 1)
            } else if day >= weekAgo {
                section = LibrarySection(id: "week", title: "This Week", order: 2)
            } else if day >= monthAgo {
                section = LibrarySection(id: "month", title: "This Month", order: 3)
            } else {
                let fmt = DateFormatter()
                fmt.dateFormat = "MMMM yyyy"
                let title = fmt.string(from: session.createdAt)
                let monthIndex = calendar.component(.year, from: session.createdAt) * 100 + calendar.component(.month, from: session.createdAt)
                section = LibrarySection(id: "month-\(monthIndex)", title: title, order: 1000 - monthIndex)
            }
            buckets[section, default: []].append(session)
        }
        for key in buckets.keys {
            buckets[key]?.sort {
                descending ? $0.createdAt > $1.createdAt : $0.createdAt < $1.createdAt
            }
        }
        return buckets
    }

    private func groupByGradeTier(_ sessions: [Session], descending: Bool) -> [LibrarySection: [Session]] {
        var buckets: [LibrarySection: [Session]] = [:]
        for session in sessions {
            let tier = session.analysis.overallGrade.tier
            let section: LibrarySection
            switch tier {
            case .excellent: section = LibrarySection(id: "tier-a", title: "A grades", order: 0)
            case .good: section = LibrarySection(id: "tier-b", title: "B grades", order: 1)
            case .needsWork: section = LibrarySection(id: "tier-c", title: "C grades", order: 2)
            case .poor: section = LibrarySection(id: "tier-d", title: "D / F", order: 3)
            }
            buckets[section, default: []].append(session)
        }
        for key in buckets.keys {
            buckets[key]?.sort {
                descending
                    ? $0.analysis.overallGrade.sortOrder > $1.analysis.overallGrade.sortOrder
                    : $0.analysis.overallGrade.sortOrder < $1.analysis.overallGrade.sortOrder
            }
        }
        return buckets
    }

    private func groupByClub(_ sessions: [Session]) -> [LibrarySection: [Session]] {
        var buckets: [LibrarySection: [Session]] = [:]
        let clubs = Array(Set(sessions.map { $0.club.capitalized })).sorted()
        for (index, club) in clubs.enumerated() {
            let section = LibrarySection(id: "club-\(club)", title: club, order: index)
            buckets[section] = sessions
                .filter { $0.club.caseInsensitiveCompare(club) == .orderedSame }
                .sorted { $0.createdAt > $1.createdAt }
        }
        return buckets
    }
}

struct LibrarySection: Hashable, Sendable {
    let id: String
    let title: String
    let order: Int
}
