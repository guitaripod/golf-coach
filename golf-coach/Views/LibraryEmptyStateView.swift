import UIKit

@MainActor
final class LibraryEmptyStateView: UIView {
    enum State {
        case noSessions
        case filtered
    }

    var onPrimaryAction: (() -> Void)?

    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let actionButton = UIButton(configuration: .filled())

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear

        iconView.tintColor = DesignSystem.Colors.tertiaryLabel
        iconView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 64, weight: .light)
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = DesignSystem.Typography.sectionTitle
        titleLabel.textColor = DesignSystem.Colors.label
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        subtitleLabel.font = .preferredFont(forTextStyle: .footnote)
        subtitleLabel.textColor = DesignSystem.Colors.secondaryLabel
        subtitleLabel.textAlignment = .center
        subtitleLabel.numberOfLines = 0
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        actionButton.translatesAutoresizingMaskIntoConstraints = false
        actionButton.addAction(UIAction { [weak self] _ in
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            self?.onPrimaryAction?()
        }, for: .touchUpInside)
        var c = actionButton.configuration ?? .filled()
        c.cornerStyle = .large
        c.baseBackgroundColor = DesignSystem.Colors.accent
        c.imagePadding = 8
        actionButton.configuration = c

        let stack = UIStackView(arrangedSubviews: [iconView, titleLabel, subtitleLabel, actionButton])
        stack.axis = .vertical
        stack.spacing = 12
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setCustomSpacing(20, after: subtitleLabel)
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -32),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -32),
            actionButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(state: State) {
        switch state {
        case .noSessions:
            iconView.image = UIImage(systemName: "figure.golf")
            titleLabel.text = "No swings yet"
            subtitleLabel.text = "Record or upload your first swing — it'll show up here, scored phase by phase."
            var c = actionButton.configuration ?? .filled()
            c.title = "Record a swing"
            c.image = UIImage(systemName: "video.fill")
            actionButton.configuration = c
            actionButton.isHidden = false
            iconView.removeAllSymbolEffects()
            iconView.addSymbolEffect(.pulse, options: .repeat(.continuous))
        case .filtered:
            iconView.image = UIImage(systemName: "line.3.horizontal.decrease.circle")
            titleLabel.text = "No matches"
            subtitleLabel.text = "Nothing in your library fits the current filter or search. Try clearing them."
            var c = actionButton.configuration ?? .filled()
            c.title = "Clear filters"
            c.image = UIImage(systemName: "xmark.circle.fill")
            actionButton.configuration = c
            actionButton.isHidden = false
            iconView.removeAllSymbolEffects()
        }
    }
}
