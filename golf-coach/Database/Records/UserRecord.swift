import Foundation
import GRDB

struct UserRecord: Codable, FetchableRecord, MutablePersistableRecord, Identifiable, Sendable {
    static let databaseTableName = "users"

    var id: String
    var appleSub: String
    var email: String?
    var name: String?
    var createdAt: Date

    enum Columns {
        static let id = Column(CodingKeys.id)
        static let appleSub = Column(CodingKeys.appleSub)
        static let email = Column(CodingKeys.email)
        static let name = Column(CodingKeys.name)
        static let createdAt = Column(CodingKeys.createdAt)
    }
}
