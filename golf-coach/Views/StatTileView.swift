import UIKit

@MainActor
final class StatTileView: UIView {
    private let captionLabel = UILabel()
    private let valueLabel = UILabel()
    private let footnoteLabel = UILabel()
    private let accent: UIColor

    init(caption: String, accent: UIColor = DesignSystem.Colors.accent) {
        self.accent = accent
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = DesignSystem.Colors.surface
        layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        layer.cornerCurve = .continuous

        captionLabel.text = caption.uppercased()
        captionLabel.font = .preferredFont(forTextStyle: .caption2).bolded()
        captionLabel.textColor = DesignSystem.Colors.tertiaryLabel
        captionLabel.translatesAutoresizingMaskIntoConstraints = false

        valueLabel.font = DesignSystem.Typography.gradeGlyph(34)
        valueLabel.textColor = DesignSystem.Colors.label
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.6
        valueLabel.numberOfLines = 1
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        footnoteLabel.font = .preferredFont(forTextStyle: .caption2)
        footnoteLabel.textColor = DesignSystem.Colors.secondaryLabel
        footnoteLabel.numberOfLines = 1
        footnoteLabel.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [captionLabel, valueLabel, footnoteLabel])
        stack.axis = .vertical
        stack.spacing = 4
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 92),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(value: String, footnote: String, accent: UIColor? = nil) {
        valueLabel.text = value
        footnoteLabel.text = footnote
        if let accent {
            valueLabel.textColor = accent
        }
    }
}
