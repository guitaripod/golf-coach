import UIKit

@MainActor
final class LibrarySessionCell: UICollectionViewListCell {
    static let reuseID = "LibrarySessionCell"

    private let avatarView = UIView()
    private let avatarIcon = UIImageView()
    private let clubLabel = UILabel()
    private let dateLabel = UILabel()
    private let summaryLabel = UILabel()
    private let gradeBadge = GradeBadgeView(size: 44)
    private let chevron = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureSubviews()
        layoutSubviewsConstraints()
        backgroundConfiguration = UIBackgroundConfiguration.listCell()
        contentView.isUserInteractionEnabled = false
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    private func configureSubviews() {
        avatarView.translatesAutoresizingMaskIntoConstraints = false
        avatarView.layer.cornerRadius = 22
        avatarView.layer.cornerCurve = .continuous
        avatarView.isUserInteractionEnabled = false
        avatarIcon.isUserInteractionEnabled = false
        clubLabel.isUserInteractionEnabled = false
        dateLabel.isUserInteractionEnabled = false
        summaryLabel.isUserInteractionEnabled = false
        gradeBadge.isUserInteractionEnabled = false
        chevron.isUserInteractionEnabled = false

        avatarIcon.image = UIImage(systemName: "figure.golf")
        avatarIcon.tintColor = DesignSystem.Colors.accent
        avatarIcon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 22, weight: .semibold)
        avatarIcon.translatesAutoresizingMaskIntoConstraints = false
        avatarView.addSubview(avatarIcon)
        NSLayoutConstraint.activate([
            avatarIcon.centerXAnchor.constraint(equalTo: avatarView.centerXAnchor),
            avatarIcon.centerYAnchor.constraint(equalTo: avatarView.centerYAnchor),
        ])

        clubLabel.font = DesignSystem.Typography.cardTitle
        clubLabel.textColor = DesignSystem.Colors.label
        clubLabel.translatesAutoresizingMaskIntoConstraints = false

        dateLabel.font = .preferredFont(forTextStyle: .caption1)
        dateLabel.textColor = DesignSystem.Colors.secondaryLabel
        dateLabel.translatesAutoresizingMaskIntoConstraints = false

        summaryLabel.font = .preferredFont(forTextStyle: .footnote)
        summaryLabel.textColor = DesignSystem.Colors.secondaryLabel
        summaryLabel.numberOfLines = 2
        summaryLabel.translatesAutoresizingMaskIntoConstraints = false

        chevron.image = UIImage(systemName: "chevron.right")
        chevron.tintColor = DesignSystem.Colors.tertiaryLabel
        chevron.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        chevron.translatesAutoresizingMaskIntoConstraints = false
    }

    private func layoutSubviewsConstraints() {
        let textStack = UIStackView(arrangedSubviews: [clubLabel, dateLabel, summaryLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.setCustomSpacing(6, after: dateLabel)

        contentView.addSubview(avatarView)
        contentView.addSubview(textStack)
        contentView.addSubview(gradeBadge)
        contentView.addSubview(chevron)

        NSLayoutConstraint.activate([
            avatarView.widthAnchor.constraint(equalToConstant: 44),
            avatarView.heightAnchor.constraint(equalToConstant: 44),
            avatarView.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            avatarView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            textStack.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 14),
            textStack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor, constant: 2),
            textStack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor, constant: -2),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: gradeBadge.leadingAnchor, constant: -10),

            gradeBadge.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -10),
            gradeBadge.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            chevron.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            chevron.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
    }

    func configure(with session: Session) {
        clubLabel.text = session.club.capitalized
        dateLabel.text = Self.dateFormatter.localizedString(for: session.createdAt, relativeTo: .now).capitalized
        summaryLabel.text = session.analysis.summary
        gradeBadge.configure(grade: session.analysis.overallGrade)
        let tint = session.analysis.overallGrade.tier.tint
        avatarView.backgroundColor = tint.withAlphaComponent(0.14)
        avatarIcon.tintColor = tint
    }

    private static let dateFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f
    }()
}
