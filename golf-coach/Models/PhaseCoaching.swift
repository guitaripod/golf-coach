import Foundation

enum PhaseCoaching {
    static func definition(for phase: SwingPhase) -> String {
        switch phase {
        case .address: "Pre-motion setup — posture, ball position, alignment."
        case .takeaway: "Club moves to roughly shaft-parallel — first move."
        case .top: "Top of the backswing — change of direction."
        case .down: "Transition through hands-at-belt-height on the way down."
        case .impact: "Ball strike — the only position that matters for the result."
        case .finish: "Balanced full follow-through."
        }
    }

    static func whyItMatters(for phase: SwingPhase) -> String {
        switch phase {
        case .address:
            return "Setup mistakes cascade through the entire swing. Most amateurs are misaligned and don't know it — the body compensates for setup errors with mid-swing fixes that create new faults."
        case .takeaway:
            return "The takeaway sets the swing plane. If the club gets offline in the first three feet, every position after it is a compensation."
        case .top:
            return "Full coil = stored power. Tour pros average ~90° of shoulder turn against ~45° hip turn — that differential (X-factor) is what unwinds at impact."
        case .down:
            return "Sequencing decides everything: hips first, then torso, then arms, then club. Casting (arms-leading) is the most common amateur fault and the biggest power leak."
        case .impact:
            return "Hip rotation through impact is critical. Stalled hips → block or slice; over-rotation → hook. Peak wrist speed here is your closest proxy for clubhead speed."
        case .finish:
            return "Balance at the finish is a tell. If you can't hold the pose for three seconds, your swing was off-plane or out of sequence."
        }
    }
}
