import UIKit

@MainActor
final class TopPriorityCardView: UIView {
    private let headerCaption = UILabel()
    private let phaseChip = UILabel()
    private let phaseChipBackground = UIView()
    private let faultLabel = UILabel()
    private let divider = UIView()
    private let drillCaption = UILabel()
    private let drillIcon = UIImageView()
    private let drillLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = DesignSystem.Colors.surface
        layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        layer.cornerCurve = .continuous

        headerCaption.text = "WORK ON THIS"
        headerCaption.font = .preferredFont(forTextStyle: .caption2).bolded()
        headerCaption.textColor = DesignSystem.Colors.tertiaryLabel
        headerCaption.translatesAutoresizingMaskIntoConstraints = false

        phaseChipBackground.translatesAutoresizingMaskIntoConstraints = false
        phaseChipBackground.layer.cornerRadius = 7
        phaseChipBackground.layer.cornerCurve = .continuous
        phaseChip.font = .systemFont(ofSize: 11, weight: .heavy)
        phaseChip.translatesAutoresizingMaskIntoConstraints = false
        phaseChipBackground.addSubview(phaseChip)
        NSLayoutConstraint.activate([
            phaseChip.topAnchor.constraint(equalTo: phaseChipBackground.topAnchor, constant: 4),
            phaseChip.bottomAnchor.constraint(equalTo: phaseChipBackground.bottomAnchor, constant: -4),
            phaseChip.leadingAnchor.constraint(equalTo: phaseChipBackground.leadingAnchor, constant: 8),
            phaseChip.trailingAnchor.constraint(equalTo: phaseChipBackground.trailingAnchor, constant: -8),
        ])
        phaseChipBackground.setContentHuggingPriority(.required, for: .horizontal)

        faultLabel.font = .preferredFont(forTextStyle: .title3).bolded()
        faultLabel.textColor = DesignSystem.Colors.label
        faultLabel.numberOfLines = 0
        faultLabel.translatesAutoresizingMaskIntoConstraints = false

        divider.backgroundColor = DesignSystem.Colors.separator
        divider.translatesAutoresizingMaskIntoConstraints = false

        drillCaption.text = "TRY THIS DRILL"
        drillCaption.font = .preferredFont(forTextStyle: .caption2).bolded()
        drillCaption.textColor = DesignSystem.Colors.tertiaryLabel
        drillCaption.translatesAutoresizingMaskIntoConstraints = false

        drillIcon.image = UIImage(
            systemName: "target",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
        )
        drillIcon.tintColor = DesignSystem.Colors.tertiaryLabel
        drillIcon.translatesAutoresizingMaskIntoConstraints = false
        drillIcon.setContentHuggingPriority(.required, for: .horizontal)

        drillLabel.font = .preferredFont(forTextStyle: .subheadline)
        drillLabel.textColor = DesignSystem.Colors.secondaryLabel
        drillLabel.numberOfLines = 0
        drillLabel.translatesAutoresizingMaskIntoConstraints = false

        let headerRow = UIStackView(arrangedSubviews: [headerCaption, phaseChipBackground, UIView()])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 8
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        let drillHeaderRow = UIStackView(arrangedSubviews: [drillIcon, drillCaption, UIView()])
        drillHeaderRow.axis = .horizontal
        drillHeaderRow.alignment = .center
        drillHeaderRow.spacing = 5
        drillHeaderRow.translatesAutoresizingMaskIntoConstraints = false

        let column = UIStackView(arrangedSubviews: [headerRow, faultLabel, divider, drillHeaderRow, drillLabel])
        column.axis = .vertical
        column.alignment = .fill
        column.spacing = 8
        column.translatesAutoresizingMaskIntoConstraints = false
        column.setCustomSpacing(10, after: headerRow)
        column.setCustomSpacing(14, after: faultLabel)
        column.setCustomSpacing(12, after: divider)
        column.setCustomSpacing(6, after: drillHeaderRow)

        addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            column.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
            column.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            column.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            divider.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(priority: SwingAnalysis.TopPriority, phaseGrade: Grade) {
        let tint = phaseGrade.tier.tint
        phaseChip.text = priority.phase.displayName.uppercased()
        phaseChip.textColor = tint
        phaseChipBackground.backgroundColor = tint.withAlphaComponent(0.16)
        faultLabel.text = priority.fault
        drillIcon.tintColor = tint
        drillLabel.text = priority.drill
    }

    @available(*, deprecated, message: "Pass the phase grade with configure(priority:phaseGrade:)")
    func configure(with priority: SwingAnalysis.TopPriority) {
        configure(priority: priority, phaseGrade: .b)
    }
}
