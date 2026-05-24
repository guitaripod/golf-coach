import UIKit

@MainActor
final class ScorecardHistoryFooterView: UIView {
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let priorBadge = UILabel()
    private let arrow = UIImageView()
    private let currentBadge = UILabel()
    private let row = UIStackView()
    private let textColumn = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = DesignSystem.Colors.surface
        layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        layer.cornerCurve = .continuous

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
        iconView.contentMode = .center
        iconView.setContentHuggingPriority(.required, for: .horizontal)

        titleLabel.font = DesignSystem.Typography.cardTitle
        titleLabel.textColor = DesignSystem.Colors.label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.textColor = DesignSystem.Colors.secondaryLabel
        detailLabel.numberOfLines = 0
        detailLabel.translatesAutoresizingMaskIntoConstraints = false

        priorBadge.font = DesignSystem.Typography.gradeGlyph(22)
        priorBadge.textAlignment = .center
        priorBadge.translatesAutoresizingMaskIntoConstraints = false

        arrow.image = UIImage(
            systemName: "arrow.right",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)
        )
        arrow.tintColor = DesignSystem.Colors.tertiaryLabel
        arrow.translatesAutoresizingMaskIntoConstraints = false

        currentBadge.font = DesignSystem.Typography.gradeGlyph(22)
        currentBadge.textAlignment = .center
        currentBadge.translatesAutoresizingMaskIntoConstraints = false

        textColumn.axis = .vertical
        textColumn.alignment = .leading
        textColumn.spacing = 2
        textColumn.translatesAutoresizingMaskIntoConstraints = false
        textColumn.addArrangedSubview(titleLabel)
        textColumn.addArrangedSubview(detailLabel)

        let deltaRow = UIStackView(arrangedSubviews: [priorBadge, arrow, currentBadge])
        deltaRow.axis = .horizontal
        deltaRow.spacing = 6
        deltaRow.alignment = .center
        deltaRow.translatesAutoresizingMaskIntoConstraints = false

        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        row.addArrangedSubview(iconView)
        row.addArrangedSubview(textColumn)
        row.addArrangedSubview(deltaRow)

        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(delta: ScorecardViewModel.HistoryDelta, club: String) {
        let priorExists = (delta.priorAvgGrade != nil)
        priorBadge.isHidden = !priorExists
        arrow.isHidden = !priorExists
        currentBadge.isHidden = !priorExists

        if let prior = delta.priorAvgGrade {
            priorBadge.text = prior.rawValue
            priorBadge.textColor = prior.tier.tint
            currentBadge.text = delta.currentGrade.rawValue
            currentBadge.textColor = delta.currentGrade.tier.tint
        }

        switch delta.direction {
        case .up:
            iconView.image = UIImage(systemName: "arrow.up.right.circle.fill")
            iconView.tintColor = DesignSystem.Colors.success
            titleLabel.text = "Trending up"
            detailLabel.text = "Better than your last \(delta.priorCount) \(club) swing\(delta.priorCount == 1 ? "" : "s")."
        case .down:
            iconView.image = UIImage(systemName: "arrow.down.right.circle.fill")
            iconView.tintColor = DesignSystem.Colors.warning
            titleLabel.text = "Slipping a bit"
            detailLabel.text = "Below your average on your last \(delta.priorCount) \(club) swing\(delta.priorCount == 1 ? "" : "s")."
        case .same:
            iconView.image = UIImage(systemName: "equal.circle.fill")
            iconView.tintColor = DesignSystem.Colors.accent
            titleLabel.text = "Holding steady"
            detailLabel.text = "Matches your average across your last \(delta.priorCount) \(club) swing\(delta.priorCount == 1 ? "" : "s")."
        case .none:
            iconView.image = UIImage(systemName: "sparkles")
            iconView.tintColor = DesignSystem.Colors.accent
            titleLabel.text = "First of its kind"
            detailLabel.text = "This is your first \(club) swing in the library."
        }
    }
}
