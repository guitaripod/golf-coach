import UIKit

@MainActor
final class TopPriorityCardView: UIView {
    private let stripe = UIView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let faultLabel = UILabel()
    private let drillLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = DesignSystem.Colors.surface
        layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        layer.cornerCurve = .continuous

        stripe.backgroundColor = DesignSystem.Colors.accent
        stripe.layer.cornerRadius = 2
        stripe.translatesAutoresizingMaskIntoConstraints = false

        iconView.image = UIImage(systemName: "exclamationmark.triangle.fill")
        iconView.tintColor = DesignSystem.Colors.accent
        iconView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = DesignSystem.Typography.cardTitle
        titleLabel.textColor = DesignSystem.Colors.label
        titleLabel.text = "Top priority"
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        faultLabel.font = .preferredFont(forTextStyle: .body)
        faultLabel.textColor = DesignSystem.Colors.label
        faultLabel.numberOfLines = 0
        faultLabel.translatesAutoresizingMaskIntoConstraints = false

        drillLabel.font = .preferredFont(forTextStyle: .footnote)
        drillLabel.textColor = DesignSystem.Colors.secondaryLabel
        drillLabel.numberOfLines = 0
        drillLabel.translatesAutoresizingMaskIntoConstraints = false

        let header = UIStackView(arrangedSubviews: [iconView, titleLabel])
        header.axis = .horizontal
        header.spacing = 6
        header.alignment = .center
        header.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [header, faultLabel, drillLabel])
        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(stripe)
        addSubview(stack)
        NSLayoutConstraint.activate([
            stripe.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            stripe.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            stripe.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stripe.widthAnchor.constraint(equalToConstant: 4),

            stack.leadingAnchor.constraint(equalTo: stripe.trailingAnchor, constant: 12),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(with priority: SwingAnalysis.TopPriority) {
        faultLabel.text = "\(priority.phase.displayName): \(priority.fault)"
        drillLabel.text = "Drill — \(priority.drill)"
    }
}
