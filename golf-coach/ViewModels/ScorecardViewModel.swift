import Combine
import Foundation

@MainActor
final class ScorecardViewModel {
    struct HistoryDelta: Sendable, Equatable {
        let priorCount: Int
        let priorAvgGrade: Grade?
        let currentGrade: Grade

        enum Direction: Sendable, Equatable { case up, down, same, none }

        var direction: Direction {
            guard let prior = priorAvgGrade else { return .none }
            if currentGrade.sortOrder < prior.sortOrder { return .up }
            if currentGrade.sortOrder > prior.sortOrder { return .down }
            return .same
        }

        var deltaText: String {
            guard let prior = priorAvgGrade else { return "First swing of this club in your library." }
            let arrow: String
            switch direction {
            case .up: arrow = "↑"
            case .down: arrow = "↓"
            case .same: arrow = "="
            case .none: arrow = ""
            }
            return "\(arrow) \(prior.rawValue) → \(currentGrade.rawValue) vs your last \(priorCount)"
        }
    }

    let sessionPublisher: CurrentValueSubject<Session, Never>
    let historyPublisher = CurrentValueSubject<HistoryDelta?, Never>(nil)
    let errorPublisher = PassthroughSubject<String, Never>()

    private(set) var session: Session
    private let database: DatabaseManager

    init(session: Session, database: DatabaseManager = .shared) {
        self.session = session
        self.database = database
        self.sessionPublisher = CurrentValueSubject(session)
        computeHistory()
    }

    func toggleFavorite() {
        let newValue = !session.isFavorite
        session.isFavorite = newValue
        sessionPublisher.send(session)
        do {
            try database.setFavorite(sessionId: session.id, isFavorite: newValue)
        } catch {
            session.isFavorite = !newValue
            sessionPublisher.send(session)
            errorPublisher.send(String(describing: error))
        }
    }

    func saveNote(_ raw: String?) {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = (trimmed?.isEmpty ?? true) ? nil : trimmed
        let old = session.note
        session.note = value
        sessionPublisher.send(session)
        do {
            try database.setNote(sessionId: session.id, note: value)
        } catch {
            session.note = old
            sessionPublisher.send(session)
            errorPublisher.send(String(describing: error))
        }
    }

    private func computeHistory() {
        do {
            let records = try database.fetchSessions(userId: session.userId)
            let prior = records
                .compactMap { try? $0.toSession() }
                .filter {
                    $0.id != session.id
                    && $0.club.caseInsensitiveCompare(session.club) == .orderedSame
                    && $0.createdAt < session.createdAt
                }
                .prefix(10)

            guard !prior.isEmpty else {
                historyPublisher.send(HistoryDelta(
                    priorCount: 0,
                    priorAvgGrade: nil,
                    currentGrade: session.analysis.overallGrade
                ))
                return
            }

            let avgOrder = Double(prior.map(\.analysis.overallGrade.sortOrder).reduce(0, +)) / Double(prior.count)
            let avgGrade = Grade.allCases.min {
                abs(Double($0.sortOrder) - avgOrder) < abs(Double($1.sortOrder) - avgOrder)
            }
            historyPublisher.send(HistoryDelta(
                priorCount: prior.count,
                priorAvgGrade: avgGrade,
                currentGrade: session.analysis.overallGrade
            ))
        } catch {
            AppLogger.error("scorecard history compute failed: \(error)", category: .library)
        }
    }
}
