import UIKit

struct PhaseInsight: Sendable, Hashable {
    let metric: String
    let value: String
    let ideal: String
    let tier: Tier

    enum Tier: Sendable {
        case good, ok, off

        var tint: UIColor {
            switch self {
            case .good: DesignSystem.Colors.success
            case .ok: DesignSystem.Colors.warning
            case .off: DesignSystem.Colors.danger
            }
        }
    }

    static func insight(for phase: SwingPhase, metrics: PoseMetrics) -> PhaseInsight? {
        switch phase {
        case .top:
            let deg = metrics.shoulderTurnDeg
            guard deg > 5 else { return nil }
            let v = Int(deg.rounded())
            return PhaseInsight(
                metric: "Shoulders",
                value: "\(v)°",
                ideal: "ideal 85–95°",
                tier: shoulderTier(deg)
            )
        case .impact:
            let mps = metrics.peakWristSpeedMps
            guard mps > 1 else { return nil }
            let rounded = String(format: "%.1f", mps)
            return PhaseInsight(
                metric: "Wrist speed",
                value: "\(rounded) m/s",
                ideal: speedContext(mps),
                tier: speedTier(mps)
            )
        case .address, .takeaway, .down, .finish:
            return nil
        }
    }

    private static func shoulderTier(_ deg: Float) -> Tier {
        if (85...95).contains(deg) { return .good }
        if (75..<85).contains(deg) || (95...105).contains(deg) { return .ok }
        return .off
    }

    private static func speedTier(_ mps: Float) -> Tier {
        if mps >= 28 { return .good }
        if mps >= 20 { return .ok }
        return .off
    }

    private static func speedContext(_ mps: Float) -> String {
        if mps >= 32 { return "tour-fast" }
        if mps >= 26 { return "solid amateur" }
        if mps >= 20 { return "steady" }
        return "slow tempo"
    }
}
