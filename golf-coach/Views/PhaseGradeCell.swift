import UIKit

@MainActor
final class PhaseGradeCell: UICollectionViewListCell {
    static let thumbnailSize = CGSize(width: 60, height: 80)

    private let thumbnailContainer = UIView()
    private let thumbnailView = UIImageView()
    private let placeholderIcon = UIImageView()
    private let phaseLabel = UILabel()
    private let gradeLabel = UILabel()
    private let noteLabel = UILabel()
    private let insightChip = PhaseInsightChipView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundConfiguration = UIBackgroundConfiguration.listCell()

        thumbnailContainer.translatesAutoresizingMaskIntoConstraints = false
        thumbnailContainer.backgroundColor = DesignSystem.Colors.background
        thumbnailContainer.layer.cornerRadius = 8
        thumbnailContainer.layer.cornerCurve = .continuous
        thumbnailContainer.clipsToBounds = true

        thumbnailView.translatesAutoresizingMaskIntoConstraints = false
        thumbnailView.contentMode = .scaleAspectFill
        thumbnailView.clipsToBounds = true
        thumbnailView.alpha = 0

        placeholderIcon.translatesAutoresizingMaskIntoConstraints = false
        placeholderIcon.image = UIImage(systemName: "figure.golf")
        placeholderIcon.tintColor = DesignSystem.Colors.tertiaryLabel
        placeholderIcon.contentMode = .center

        thumbnailContainer.addSubview(placeholderIcon)
        thumbnailContainer.addSubview(thumbnailView)

        phaseLabel.font = DesignSystem.Typography.cardTitle
        phaseLabel.textColor = DesignSystem.Colors.label
        phaseLabel.translatesAutoresizingMaskIntoConstraints = false

        noteLabel.font = DesignSystem.Typography.cardBody
        noteLabel.textColor = DesignSystem.Colors.secondaryLabel
        noteLabel.numberOfLines = 0
        noteLabel.translatesAutoresizingMaskIntoConstraints = false

        gradeLabel.font = DesignSystem.Typography.gradeGlyph(28)
        gradeLabel.textAlignment = .right
        gradeLabel.setContentHuggingPriority(.required, for: .horizontal)
        gradeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        gradeLabel.translatesAutoresizingMaskIntoConstraints = false

        insightChip.translatesAutoresizingMaskIntoConstraints = false

        let titleRow = UIStackView(arrangedSubviews: [phaseLabel, gradeLabel])
        titleRow.axis = .horizontal
        titleRow.alignment = .firstBaseline
        titleRow.spacing = 8

        let textStack = UIStackView(arrangedSubviews: [titleRow, noteLabel, insightChip])
        textStack.axis = .vertical
        textStack.spacing = 6
        textStack.alignment = .leading
        textStack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(thumbnailContainer)
        contentView.addSubview(textStack)

        NSLayoutConstraint.activate([
            thumbnailContainer.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            thumbnailContainer.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            thumbnailContainer.widthAnchor.constraint(equalToConstant: Self.thumbnailSize.width),
            thumbnailContainer.heightAnchor.constraint(equalToConstant: Self.thumbnailSize.height),
            thumbnailContainer.topAnchor.constraint(greaterThanOrEqualTo: contentView.layoutMarginsGuide.topAnchor),
            thumbnailContainer.bottomAnchor.constraint(lessThanOrEqualTo: contentView.layoutMarginsGuide.bottomAnchor),

            thumbnailView.topAnchor.constraint(equalTo: thumbnailContainer.topAnchor),
            thumbnailView.leadingAnchor.constraint(equalTo: thumbnailContainer.leadingAnchor),
            thumbnailView.trailingAnchor.constraint(equalTo: thumbnailContainer.trailingAnchor),
            thumbnailView.bottomAnchor.constraint(equalTo: thumbnailContainer.bottomAnchor),

            placeholderIcon.centerXAnchor.constraint(equalTo: thumbnailContainer.centerXAnchor),
            placeholderIcon.centerYAnchor.constraint(equalTo: thumbnailContainer.centerYAnchor),

            textStack.leadingAnchor.constraint(equalTo: thumbnailContainer.trailingAnchor, constant: 12),
            textStack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            textStack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            textStack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),

            insightChip.heightAnchor.constraint(greaterThanOrEqualToConstant: 22),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func prepareForReuse() {
        super.prepareForReuse()
        thumbnailView.image = nil
        thumbnailView.alpha = 0
    }

    func configure(phase: SwingAnalysis.Phase, frame: UIImage?, insight: PhaseInsight?) {
        phaseLabel.text = phase.phase.displayName
        noteLabel.text = phase.note
        gradeLabel.text = phase.grade.rawValue
        gradeLabel.textColor = phase.grade.tier.tint

        if let frame {
            thumbnailView.image = frame
            if thumbnailView.alpha < 1 {
                UIView.animate(withDuration: 0.18) { [weak self] in
                    self?.thumbnailView.alpha = 1
                }
            }
        } else {
            thumbnailView.image = nil
            thumbnailView.alpha = 0
        }

        if let insight {
            insightChip.isHidden = false
            insightChip.configure(insight: insight)
        } else {
            insightChip.isHidden = true
        }
    }
}

@MainActor
final class PhaseInsightChipView: UIView {
    private let metricLabel = UILabel()
    private let valueLabel = UILabel()
    private let idealLabel = UILabel()
    private let dot = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = DesignSystem.Colors.background
        layer.cornerRadius = 11
        layer.cornerCurve = .continuous

        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.layer.cornerRadius = 3

        metricLabel.font = .preferredFont(forTextStyle: .caption2)
        metricLabel.textColor = DesignSystem.Colors.secondaryLabel
        metricLabel.translatesAutoresizingMaskIntoConstraints = false

        valueLabel.font = UIFont.monospacedDigitSystemFont(
            ofSize: UIFont.preferredFont(forTextStyle: .caption1).pointSize,
            weight: .semibold
        )
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        idealLabel.font = .preferredFont(forTextStyle: .caption2)
        idealLabel.textColor = DesignSystem.Colors.tertiaryLabel
        idealLabel.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [dot, metricLabel, valueLabel, idealLabel])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(stack)
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 6),
            dot.heightAnchor.constraint(equalToConstant: 6),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(insight: PhaseInsight) {
        metricLabel.text = insight.metric
        valueLabel.text = insight.value
        valueLabel.textColor = insight.tier.tint
        idealLabel.text = "· \(insight.ideal)"
        dot.backgroundColor = insight.tier.tint
    }
}
