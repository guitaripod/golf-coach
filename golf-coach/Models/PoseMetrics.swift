import Foundation

struct PoseMetrics: Codable, Hashable, Sendable {
    let tempoMs: Int
    let backswingMs: Int
    let downswingMs: Int
    let backswingDownswingRatio: Float
    let shoulderTurnDeg: Float
    let hipTurnDeg: Float
    let headSwayCm: Float
    let planeDeg: Float
    let peakWristSpeedMps: Float

    init(
        tempoMs: Int,
        backswingMs: Int = 0,
        downswingMs: Int = 0,
        backswingDownswingRatio: Float,
        shoulderTurnDeg: Float,
        hipTurnDeg: Float,
        headSwayCm: Float,
        planeDeg: Float,
        peakWristSpeedMps: Float = 0
    ) {
        self.tempoMs = tempoMs
        self.backswingMs = backswingMs
        self.downswingMs = downswingMs
        self.backswingDownswingRatio = backswingDownswingRatio
        self.shoulderTurnDeg = shoulderTurnDeg
        self.hipTurnDeg = hipTurnDeg
        self.headSwayCm = headSwayCm
        self.planeDeg = planeDeg
        self.peakWristSpeedMps = peakWristSpeedMps
    }

    static let zero = PoseMetrics(
        tempoMs: 0,
        backswingMs: 0,
        downswingMs: 0,
        backswingDownswingRatio: 0,
        shoulderTurnDeg: 0,
        hipTurnDeg: 0,
        headSwayCm: 0,
        planeDeg: 0,
        peakWristSpeedMps: 0
    )

    enum CodingKeys: String, CodingKey {
        case tempoMs
        case backswingMs
        case downswingMs
        case backswingDownswingRatio
        case shoulderTurnDeg
        case hipTurnDeg
        case headSwayCm
        case planeDeg
        case peakWristSpeedMps
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tempoMs = try c.decodeIfPresent(Int.self, forKey: .tempoMs) ?? 0
        backswingMs = try c.decodeIfPresent(Int.self, forKey: .backswingMs) ?? 0
        downswingMs = try c.decodeIfPresent(Int.self, forKey: .downswingMs) ?? 0
        backswingDownswingRatio = try c.decodeIfPresent(Float.self, forKey: .backswingDownswingRatio) ?? 0
        shoulderTurnDeg = try c.decodeIfPresent(Float.self, forKey: .shoulderTurnDeg) ?? 0
        hipTurnDeg = try c.decodeIfPresent(Float.self, forKey: .hipTurnDeg) ?? 0
        headSwayCm = try c.decodeIfPresent(Float.self, forKey: .headSwayCm) ?? 0
        planeDeg = try c.decodeIfPresent(Float.self, forKey: .planeDeg) ?? 0
        peakWristSpeedMps = try c.decodeIfPresent(Float.self, forKey: .peakWristSpeedMps) ?? 0
    }
}
