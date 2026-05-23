import Foundation

struct PoseMetrics: Codable, Hashable, Sendable {
    let tempoMs: Int
    let backswingDownswingRatio: Float
    let shoulderTurnDeg: Float
    let hipTurnDeg: Float
    let headSwayCm: Float
    let planeDeg: Float

    static let zero = PoseMetrics(
        tempoMs: 0,
        backswingDownswingRatio: 0,
        shoulderTurnDeg: 0,
        hipTurnDeg: 0,
        headSwayCm: 0,
        planeDeg: 0
    )

    enum CodingKeys: String, CodingKey {
        case tempoMs = "tempoMs"
        case backswingDownswingRatio = "backswingDownswingRatio"
        case shoulderTurnDeg = "shoulderTurnDeg"
        case hipTurnDeg = "hipTurnDeg"
        case headSwayCm = "headSwayCm"
        case planeDeg = "planeDeg"
    }
}
