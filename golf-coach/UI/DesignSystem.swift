import UIKit

enum DesignSystem {
    enum Colors {
        static let background: UIColor = .systemGroupedBackground
        static let surface: UIColor = .secondarySystemGroupedBackground
        static let accent: UIColor = UIColor(named: "AccentColor") ?? .systemOrange
        static let success: UIColor = .systemGreen
        static let warning: UIColor = .systemYellow
        static let danger: UIColor = .systemRed
        static let separator: UIColor = .separator
        static let label: UIColor = .label
        static let secondaryLabel: UIColor = .secondaryLabel
        static let tertiaryLabel: UIColor = .tertiaryLabel
    }

    enum Layout {
        static let cardCornerRadius: CGFloat = 14
        static let pillCornerRadius: CGFloat = 22
        static let badgeCornerRadius: CGFloat = 999
        static let hPad: CGFloat = 16
        static let vPad: CGFloat = 12
        static let stackSpacing: CGFloat = 10
        static let sectionSpacing: CGFloat = 24
    }

    enum Typography {
        static func gradeGlyph(_ size: CGFloat = 34) -> UIFont {
            UIFont.systemFont(ofSize: size, weight: .bold, width: .standard).rounded()
        }

        static let title: UIFont = .preferredFont(forTextStyle: .largeTitle).bolded()
        static let sectionTitle: UIFont = .preferredFont(forTextStyle: .title3).bolded()
        static let cardTitle: UIFont = .preferredFont(forTextStyle: .headline)
        static let cardBody: UIFont = .preferredFont(forTextStyle: .subheadline)
        static let footnoteMono: UIFont = .monospacedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize, weight: .regular)
    }
}
