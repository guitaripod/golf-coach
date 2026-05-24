import Foundation
import GRDB

final class DatabaseManager: @unchecked Sendable {
    static let shared = DatabaseManager()

    let dbQueue: DatabaseQueue

    private init() {
        do {
            let support = try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            let dir = support.appendingPathComponent("golf-coach", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let path = dir.appendingPathComponent("golf-coach.sqlite").path
            dbQueue = try DatabaseQueue(path: path)
            try Self.runMigrations(dbQueue)
            AppLogger.info("database opened at \(path)", category: .database)
        } catch {
            fatalError("Database init failed: \(error)")
        }
    }

    init(inMemoryName: String) throws {
        dbQueue = try DatabaseQueue(named: inMemoryName)
        try Self.runMigrations(dbQueue)
    }

    private static func runMigrations(_ db: DatabaseQueue) throws {
        var m = DatabaseMigrator()
        m.registerMigration("v1") { db in
            try db.create(table: "users") { t in
                t.primaryKey("id", .text)
                t.column("appleSub", .text).notNull().unique()
                t.column("email", .text)
                t.column("name", .text)
                t.column("createdAt", .datetime).notNull()
            }
            try db.create(table: "sessions") { t in
                t.primaryKey("id", .text)
                t.column("userId", .text).notNull().references("users", onDelete: .cascade)
                t.column("videoPath", .text).notNull()
                t.column("club", .text).notNull()
                t.column("analysisJSON", .text).notNull()
                t.column("poseMetricsJSON", .text).notNull()
                t.column("createdAt", .datetime).notNull()
            }
            try db.create(index: "idx_sessions_userId_createdAt", on: "sessions", columns: ["userId", "createdAt"])
        }
        m.registerMigration("v2_session_favorites_notes") { db in
            try db.alter(table: "sessions") { t in
                t.add(column: "isFavorite", .boolean).notNull().defaults(to: false)
                t.add(column: "note", .text)
            }
            try db.create(index: "idx_sessions_userId_isFavorite", on: "sessions", columns: ["userId", "isFavorite"])
        }
        try m.migrate(db)
    }

    func upsertUser(_ user: UserRecord) throws -> UserRecord {
        try dbQueue.write { db in
            if var existing = try UserRecord.fetchOne(db, key: user.id) {
                existing.email = user.email ?? existing.email
                existing.name = user.name ?? existing.name
                if existing.appleSub.isEmpty { existing.appleSub = user.appleSub }
                try existing.update(db)
                return existing
            } else {
                var inserted = user
                try inserted.insert(db)
                return inserted
            }
        }
    }

    func ensureUserExists(id: String) throws {
        try dbQueue.write { db in
            if try UserRecord.fetchOne(db, key: id) == nil {
                var record = UserRecord(id: id, appleSub: id, email: nil, name: nil, createdAt: Date())
                try record.insert(db)
            }
        }
    }

    func fetchUser(byAppleSub appleSub: String) throws -> UserRecord? {
        try dbQueue.read { db in
            try UserRecord.filter(UserRecord.Columns.appleSub == appleSub).fetchOne(db)
        }
    }

    func fetchUser(id: String) throws -> UserRecord? {
        try dbQueue.read { db in
            try UserRecord.fetchOne(db, key: id)
        }
    }

    func insertSession(_ session: SessionRecord) throws {
        var copy = session
        try dbQueue.write { db in
            try copy.insert(db)
        }
    }

    func fetchSessions(userId: String) throws -> [SessionRecord] {
        try dbQueue.read { db in
            try SessionRecord
                .filter(SessionRecord.Columns.userId == userId)
                .order(SessionRecord.Columns.createdAt.desc)
                .fetchAll(db)
        }
    }

    func fetchSession(id: String) throws -> SessionRecord? {
        try dbQueue.read { db in
            try SessionRecord.fetchOne(db, key: id)
        }
    }

    func deleteSession(id: String) throws {
        _ = try dbQueue.write { db in
            try SessionRecord.deleteOne(db, key: id)
        }
    }

    func deleteSessions(ids: [String]) throws {
        guard !ids.isEmpty else { return }
        _ = try dbQueue.write { db in
            try SessionRecord
                .filter(ids.contains(SessionRecord.Columns.id))
                .deleteAll(db)
        }
    }

    func setFavorite(sessionId: String, isFavorite: Bool) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE sessions SET isFavorite = ? WHERE id = ?",
                arguments: [isFavorite, sessionId]
            )
        }
    }

    func setNote(sessionId: String, note: String?) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE sessions SET note = ? WHERE id = ?",
                arguments: [note, sessionId]
            )
        }
    }

    func eraseAllUserData() throws {
        try dbQueue.write { db in
            _ = try SessionRecord.deleteAll(db)
            _ = try UserRecord.deleteAll(db)
        }
        AppLogger.info("local user data erased", category: .database)
    }
}
