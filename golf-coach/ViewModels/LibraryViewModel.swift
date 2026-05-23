import Combine
import Foundation
import UIKit

@MainActor
final class LibraryViewModel {
    typealias Snapshot = NSDiffableDataSourceSnapshot<Int, Session>

    let snapshotPublisher = PassthroughSubject<Snapshot, Never>()
    let errorPublisher = PassthroughSubject<String, Never>()
    private(set) var sessions: [Session] = []

    private let database: DatabaseManager
    private let auth: any AuthProviding

    init(database: DatabaseManager = .shared, auth: any AuthProviding = AuthService.shared) {
        self.database = database
        self.auth = auth
    }

    func reload() {
        guard let userId = auth.currentUser?.id else {
            sessions = []
            push()
            return
        }
        do {
            let records = try database.fetchSessions(userId: userId)
            sessions = records.compactMap { try? $0.toSession() }
            push()
        } catch {
            AppLogger.error("library reload failed: \(error)", category: .library)
            errorPublisher.send(String(describing: error))
        }
    }

    func insert(record: SessionRecord) {
        do {
            try database.insertSession(record)
            reload()
        } catch {
            AppLogger.error("library insert failed: \(error)", category: .library)
            errorPublisher.send(String(describing: error))
        }
    }

    private func push() {
        var snapshot = Snapshot()
        snapshot.appendSections([0])
        snapshot.appendItems(sessions, toSection: 0)
        snapshotPublisher.send(snapshot)
    }
}
