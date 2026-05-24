import UIKit

@MainActor
final class LibrarySelectionToolbar: UIView {
    var onShare: (() -> Void)?
    var onDelete: (() -> Void)?

    private let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
    private let countLabel = UILabel()
    private let shareButton = UIButton(configuration: .filled())
    private let deleteButton = UIButton(configuration: .filled())

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        alpha = 0

        blur.translatesAutoresizingMaskIntoConstraints = false
        blur.layer.cornerRadius = 18
        blur.layer.cornerCurve = .continuous
        blur.clipsToBounds = true
        blur.layer.borderColor = UIColor.separator.withAlphaComponent(0.4).cgColor
        blur.layer.borderWidth = 0.5
        addSubview(blur)

        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 14
        layer.shadowOffset = CGSize(width: 0, height: 4)

        countLabel.font = .preferredFont(forTextStyle: .subheadline).bolded()
        countLabel.textColor = DesignSystem.Colors.label
        countLabel.text = "0 selected"
        countLabel.translatesAutoresizingMaskIntoConstraints = false

        var shareConfig = UIButton.Configuration.plain()
        shareConfig.image = UIImage(
            systemName: "square.and.arrow.up",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        )
        shareConfig.baseForegroundColor = DesignSystem.Colors.accent
        shareButton.configuration = shareConfig
        shareButton.translatesAutoresizingMaskIntoConstraints = false
        shareButton.addAction(UIAction { [weak self] _ in
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            self?.onShare?()
        }, for: .touchUpInside)
        shareButton.accessibilityLabel = "Share selected"

        var deleteConfig = UIButton.Configuration.plain()
        deleteConfig.image = UIImage(
            systemName: "trash",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        )
        deleteConfig.baseForegroundColor = DesignSystem.Colors.danger
        deleteButton.configuration = deleteConfig
        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        deleteButton.addAction(UIAction { [weak self] _ in
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            self?.onDelete?()
        }, for: .touchUpInside)
        deleteButton.accessibilityLabel = "Delete selected"

        let row = UIStackView(arrangedSubviews: [shareButton, countLabel, deleteButton])
        row.axis = .horizontal
        row.alignment = .center
        row.distribution = .equalCentering
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false

        blur.contentView.addSubview(row)

        NSLayoutConstraint.activate([
            blur.topAnchor.constraint(equalTo: topAnchor),
            blur.bottomAnchor.constraint(equalTo: bottomAnchor),
            blur.leadingAnchor.constraint(equalTo: leadingAnchor),
            blur.trailingAnchor.constraint(equalTo: trailingAnchor),

            row.leadingAnchor.constraint(equalTo: blur.contentView.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: blur.contentView.trailingAnchor, constant: -16),
            row.topAnchor.constraint(equalTo: blur.contentView.topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: blur.contentView.bottomAnchor, constant: -10),

            shareButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 44),
            deleteButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 44),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 56),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(selectedCount: Int) {
        countLabel.text = selectedCount == 0 ? "Select swings" : "\(selectedCount) selected"
        let enabled = selectedCount > 0
        shareButton.isEnabled = enabled
        deleteButton.isEnabled = enabled
        UIView.animate(withDuration: 0.18) {
            self.shareButton.alpha = enabled ? 1 : 0.4
            self.deleteButton.alpha = enabled ? 1 : 0.4
        }
    }
}
