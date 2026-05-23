import UIKit

@MainActor
final class PhaseGradeCell: UICollectionViewListCell {
    private let phaseLabel = UILabel()
    private let noteLabel = UILabel()
    private let gradeLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundConfiguration = UIBackgroundConfiguration.listCell()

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
        gradeLabel.translatesAutoresizingMaskIntoConstraints = false

        let textStack = UIStackView(arrangedSubviews: [phaseLabel, noteLabel])
        textStack.axis = .vertical
        textStack.spacing = 4
        textStack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(textStack)
        contentView.addSubview(gradeLabel)
        NSLayoutConstraint.activate([
            textStack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            textStack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            textStack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: gradeLabel.leadingAnchor, constant: -8),
            gradeLabel.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            gradeLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(with phase: SwingAnalysis.Phase) {
        phaseLabel.text = phase.phase.displayName
        noteLabel.text = phase.note
        gradeLabel.text = phase.grade.rawValue
        gradeLabel.textColor = phase.grade.tier.tint
    }
}
