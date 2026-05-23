import UIKit

enum Grade: String, Codable, CaseIterable, Sendable, Comparable {
    case aPlus = "A+"
    case a = "A"
    case aMinus = "A-"
    case bPlus = "B+"
    case b = "B"
    case bMinus = "B-"
    case cPlus = "C+"
    case c = "C"
    case cMinus = "C-"
    case d = "D"
    case f = "F"

    var sortOrder: Int {
        switch self {
        case .aPlus: 0
        case .a: 1
        case .aMinus: 2
        case .bPlus: 3
        case .b: 4
        case .bMinus: 5
        case .cPlus: 6
        case .c: 7
        case .cMinus: 8
        case .d: 9
        case .f: 10
        }
    }

    var tier: Tier {
        switch self {
        case .aPlus, .a, .aMinus: .excellent
        case .bPlus, .b, .bMinus: .good
        case .cPlus, .c, .cMinus: .needsWork
        case .d, .f: .poor
        }
    }

    static func < (lhs: Grade, rhs: Grade) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }

    enum Tier: Sendable {
        case excellent, good, needsWork, poor

        var tint: UIColor {
            switch self {
            case .excellent: DesignSystem.Colors.success
            case .good: DesignSystem.Colors.accent
            case .needsWork: DesignSystem.Colors.warning
            case .poor: DesignSystem.Colors.danger
            }
        }
    }
}
