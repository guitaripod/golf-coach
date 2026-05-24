import UIKit

@MainActor
final class LibrarySessionCell: UICollectionViewListCell {
    static let reuseID = "LibrarySessionCell"

    var onWatchTap: (() -> Void)?

    private let thumbnailContainer = UIControl()
    private let thumbnailView = UIImageView()
    private let thumbnailPlaceholder = UIImageView()
    private let gradientOverlay = GradientView()
    private let gradeBadge = GradeBadgeView(size: 30)
    private let favoriteOverlay = UIImageView()
    private let playOverlay = UIImageView()

    private let clubLabel = UILabel()
    private let metaLabel = UILabel()
    private let summaryLabel = UILabel()
    private let phaseStripStack = UIStackView()
    private let metricsStack = UIStackView()
    private let tempoChip = MicroChipView(symbol: "metronome")
    private let planeChip = MicroChipView(symbol: "ruler")
    private let turnChip = MicroChipView(symbol: "arrow.triangle.2.circlepath")
    private let noteIndicator = UIImageView()

    private var sessionId: String?
    private var thumbnailTask: Task<Void, Never>?

    private static let thumbnailWidth: CGFloat = 76
    private static let thumbnailAspect: CGFloat = 2.0

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureSubviews()
        layoutHierarchy()
        backgroundConfiguration = UIBackgroundConfiguration.listCell()
        contentView.isUserInteractionEnabled = true
        accessibilityTraits = .button
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func prepareForReuse() {
        super.prepareForReuse()
        thumbnailTask?.cancel()
        thumbnailTask = nil
        sessionId = nil
        thumbnailView.image = nil
        thumbnailView.isHidden = true
        thumbnailPlaceholder.isHidden = false
        favoriteOverlay.isHidden = true
        noteIndicator.isHidden = true
        playOverlay.alpha = 0.6
    }

    private func configureSubviews() {
        thumbnailContainer.translatesAutoresizingMaskIntoConstraints = false
        thumbnailContainer.backgroundColor = UIColor(white: 0.06, alpha: 1)
        thumbnailContainer.layer.cornerRadius = 10
        thumbnailContainer.layer.cornerCurve = .continuous
        thumbnailContainer.clipsToBounds = true
        thumbnailContainer.accessibilityLabel = "Watch swing"
        thumbnailContainer.accessibilityTraits = .button
        thumbnailContainer.addAction(UIAction { [weak self] _ in
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            self?.onWatchTap?()
        }, for: .touchUpInside)
        thumbnailContainer.addAction(UIAction { [weak self] _ in
            UIView.animate(withDuration: 0.08) {
                self?.thumbnailContainer.alpha = 0.7
            }
        }, for: .touchDown)
        let restoreAlpha = UIAction { [weak self] _ in
            UIView.animate(withDuration: 0.18) {
                self?.thumbnailContainer.alpha = 1
            }
        }
        thumbnailContainer.addAction(restoreAlpha, for: .touchUpInside)
        thumbnailContainer.addAction(restoreAlpha, for: .touchUpOutside)
        thumbnailContainer.addAction(restoreAlpha, for: .touchCancel)

        thumbnailView.translatesAutoresizingMaskIntoConstraints = false
        thumbnailView.contentMode = .scaleAspectFill
        thumbnailView.clipsToBounds = true
        thumbnailView.isHidden = true
        thumbnailView.isUserInteractionEnabled = false

        thumbnailPlaceholder.translatesAutoresizingMaskIntoConstraints = false
        thumbnailPlaceholder.image = UIImage(
            systemName: "figure.golf",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 24, weight: .regular)
        )
        thumbnailPlaceholder.tintColor = UIColor.white.withAlphaComponent(0.32)
        thumbnailPlaceholder.contentMode = .center
        thumbnailPlaceholder.isUserInteractionEnabled = false

        gradientOverlay.translatesAutoresizingMaskIntoConstraints = false
        gradientOverlay.colors = [
            UIColor.black.withAlphaComponent(0).cgColor,
            UIColor.black.withAlphaComponent(0.55).cgColor,
        ]
        gradientOverlay.startPoint = CGPoint(x: 0.5, y: 0.4)
        gradientOverlay.endPoint = CGPoint(x: 0.5, y: 1)
        gradientOverlay.isUserInteractionEnabled = false

        playOverlay.translatesAutoresizingMaskIntoConstraints = false
        playOverlay.image = UIImage(
            systemName: "play.circle.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 26, weight: .regular)
        )
        playOverlay.tintColor = UIColor.white.withAlphaComponent(0.92)
        playOverlay.alpha = 0.6
        playOverlay.layer.shadowColor = UIColor.black.cgColor
        playOverlay.layer.shadowOpacity = 0.5
        playOverlay.layer.shadowRadius = 4
        playOverlay.layer.shadowOffset = .zero
        playOverlay.isUserInteractionEnabled = false

        favoriteOverlay.translatesAutoresizingMaskIntoConstraints = false
        favoriteOverlay.image = UIImage(
            systemName: "star.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        )
        favoriteOverlay.tintColor = DesignSystem.Colors.warning
        favoriteOverlay.isHidden = true
        favoriteOverlay.layer.shadowColor = UIColor.black.cgColor
        favoriteOverlay.layer.shadowOpacity = 0.4
        favoriteOverlay.layer.shadowRadius = 2
        favoriteOverlay.layer.shadowOffset = .zero
        favoriteOverlay.isUserInteractionEnabled = false

        gradeBadge.translatesAutoresizingMaskIntoConstraints = false
        gradeBadge.isUserInteractionEnabled = false
        gradeBadge.layer.shadowColor = UIColor.black.cgColor
        gradeBadge.layer.shadowOpacity = 0.35
        gradeBadge.layer.shadowRadius = 4
        gradeBadge.layer.shadowOffset = CGSize(width: 0, height: 2)

        clubLabel.font = DesignSystem.Typography.cardTitle
        clubLabel.textColor = DesignSystem.Colors.label
        clubLabel.translatesAutoresizingMaskIntoConstraints = false
        clubLabel.adjustsFontForContentSizeCategory = true
        clubLabel.isUserInteractionEnabled = false

        metaLabel.font = .preferredFont(forTextStyle: .caption1)
        metaLabel.textColor = DesignSystem.Colors.secondaryLabel
        metaLabel.translatesAutoresizingMaskIntoConstraints = false
        metaLabel.isUserInteractionEnabled = false

        summaryLabel.font = .preferredFont(forTextStyle: .footnote)
        summaryLabel.textColor = DesignSystem.Colors.secondaryLabel
        summaryLabel.numberOfLines = 3
        summaryLabel.translatesAutoresizingMaskIntoConstraints = false
        summaryLabel.isUserInteractionEnabled = false

        phaseStripStack.axis = .horizontal
        phaseStripStack.spacing = 4
        phaseStripStack.alignment = .center
        phaseStripStack.distribution = .fill
        phaseStripStack.translatesAutoresizingMaskIntoConstraints = false
        phaseStripStack.isUserInteractionEnabled = false

        metricsStack.axis = .horizontal
        metricsStack.spacing = 6
        metricsStack.alignment = .center
        metricsStack.translatesAutoresizingMaskIntoConstraints = false
        metricsStack.isUserInteractionEnabled = false

        noteIndicator.image = UIImage(
            systemName: "note.text",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        )
        noteIndicator.tintColor = DesignSystem.Colors.secondaryLabel
        noteIndicator.translatesAutoresizingMaskIntoConstraints = false
        noteIndicator.isHidden = true
        noteIndicator.isUserInteractionEnabled = false
    }

    private func layoutHierarchy() {
        thumbnailContainer.addSubview(thumbnailPlaceholder)
        thumbnailContainer.addSubview(thumbnailView)
        thumbnailContainer.addSubview(gradientOverlay)
        thumbnailContainer.addSubview(playOverlay)
        thumbnailContainer.addSubview(favoriteOverlay)
        thumbnailContainer.addSubview(gradeBadge)

        let titleRow = UIStackView(arrangedSubviews: [clubLabel, noteIndicator, UIView()])
        titleRow.axis = .horizontal
        titleRow.alignment = .center
        titleRow.spacing = 6
        titleRow.translatesAutoresizingMaskIntoConstraints = false
        titleRow.isUserInteractionEnabled = false

        let textStack = UIStackView(arrangedSubviews: [titleRow, metaLabel, summaryLabel, phaseStripStack, metricsStack])
        textStack.axis = .vertical
        textStack.spacing = 4
        textStack.alignment = .leading
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.setCustomSpacing(2, after: titleRow)
        textStack.setCustomSpacing(6, after: summaryLabel)
        textStack.setCustomSpacing(6, after: phaseStripStack)
        textStack.isUserInteractionEnabled = false

        contentView.addSubview(thumbnailContainer)
        contentView.addSubview(textStack)

        NSLayoutConstraint.activate([
            thumbnailContainer.widthAnchor.constraint(equalToConstant: Self.thumbnailWidth),
            thumbnailContainer.heightAnchor.constraint(equalTo: thumbnailContainer.widthAnchor, multiplier: Self.thumbnailAspect),
            thumbnailContainer.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            thumbnailContainer.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            thumbnailContainer.bottomAnchor.constraint(lessThanOrEqualTo: contentView.layoutMarginsGuide.bottomAnchor),

            thumbnailView.topAnchor.constraint(equalTo: thumbnailContainer.topAnchor),
            thumbnailView.leadingAnchor.constraint(equalTo: thumbnailContainer.leadingAnchor),
            thumbnailView.trailingAnchor.constraint(equalTo: thumbnailContainer.trailingAnchor),
            thumbnailView.bottomAnchor.constraint(equalTo: thumbnailContainer.bottomAnchor),

            thumbnailPlaceholder.centerXAnchor.constraint(equalTo: thumbnailContainer.centerXAnchor),
            thumbnailPlaceholder.centerYAnchor.constraint(equalTo: thumbnailContainer.centerYAnchor),

            gradientOverlay.leadingAnchor.constraint(equalTo: thumbnailContainer.leadingAnchor),
            gradientOverlay.trailingAnchor.constraint(equalTo: thumbnailContainer.trailingAnchor),
            gradientOverlay.bottomAnchor.constraint(equalTo: thumbnailContainer.bottomAnchor),
            gradientOverlay.heightAnchor.constraint(equalToConstant: 56),

            playOverlay.centerXAnchor.constraint(equalTo: thumbnailContainer.centerXAnchor),
            playOverlay.centerYAnchor.constraint(equalTo: thumbnailContainer.centerYAnchor),

            gradeBadge.trailingAnchor.constraint(equalTo: thumbnailContainer.trailingAnchor, constant: -5),
            gradeBadge.bottomAnchor.constraint(equalTo: thumbnailContainer.bottomAnchor, constant: -5),

            favoriteOverlay.topAnchor.constraint(equalTo: thumbnailContainer.topAnchor, constant: 6),
            favoriteOverlay.leadingAnchor.constraint(equalTo: thumbnailContainer.leadingAnchor, constant: 6),

            textStack.leadingAnchor.constraint(equalTo: thumbnailContainer.trailingAnchor, constant: 12),
            textStack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor, constant: 2),
            textStack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.layoutMarginsGuide.bottomAnchor, constant: -2),
            textStack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
        ])
    }

    func configure(with session: Session) {
        sessionId = session.id
        clubLabel.text = session.club.capitalized
        metaLabel.text = Self.metaText(for: session)
        summaryLabel.text = session.analysis.summary
        gradeBadge.configure(grade: session.analysis.overallGrade)
        favoriteOverlay.isHidden = !session.isFavorite
        noteIndicator.isHidden = (session.note?.isEmpty ?? true)
        rebuildPhaseStrip(phases: session.analysis.phases)
        rebuildMetricsRow(metrics: session.poseMetrics)
        loadThumbnail(for: session)

        accessibilityLabel = "\(session.club.capitalized), graded \(session.analysis.overallGrade.rawValue)\(session.isFavorite ? ", favorited" : "")"
    }

    private func rebuildPhaseStrip(phases: [SwingAnalysis.Phase]) {
        phaseStripStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let sorted = phases.sorted { $0.phase.canonicalOrder < $1.phase.canonicalOrder }
        for phase in sorted {
            let pill = PhaseGradePill(grade: phase.grade, label: phase.phase.displayName.prefix(1).uppercased())
            phaseStripStack.addArrangedSubview(pill)
        }
    }

    private func rebuildMetricsRow(metrics: PoseMetrics) {
        metricsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        var anyShown = false
        if metrics.tempoMs > 0 {
            tempoChip.setValue(String(format: "%.1fs", Double(metrics.tempoMs) / 1000.0))
            metricsStack.addArrangedSubview(tempoChip)
            anyShown = true
        }
        if metrics.planeDeg > 0 {
            planeChip.setValue("\(Int(metrics.planeDeg))°")
            metricsStack.addArrangedSubview(planeChip)
            anyShown = true
        }
        if metrics.shoulderTurnDeg > 0 {
            turnChip.setValue("\(Int(metrics.shoulderTurnDeg))°")
            metricsStack.addArrangedSubview(turnChip)
            anyShown = true
        }
        metricsStack.isHidden = !anyShown
    }

    private func loadThumbnail(for session: Session) {
        if let cached = ThumbnailCache.shared.cached(sessionId: session.id) {
            applyThumbnail(cached, animated: false)
            return
        }
        let id = session.id
        thumbnailTask = Task { [weak self] in
            let image = await ThumbnailCache.shared.thumbnail(for: session)
            guard let self, self.sessionId == id, !Task.isCancelled else { return }
            self.applyThumbnail(image, animated: true)
        }
    }

    private func applyThumbnail(_ image: UIImage?, animated: Bool) {
        guard let image else {
            thumbnailView.isHidden = true
            thumbnailPlaceholder.isHidden = false
            return
        }
        thumbnailView.image = image
        thumbnailView.isHidden = false
        thumbnailPlaceholder.isHidden = true
        if animated {
            thumbnailView.alpha = 0
            UIView.animate(withDuration: 0.22) {
                self.thumbnailView.alpha = 1
            }
        }
    }

    private static let metaFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f
    }()

    private static func metaText(for session: Session) -> String {
        let date = metaFormatter.localizedString(for: session.createdAt, relativeTo: .now)
        return "\(date) · Top: \(session.analysis.topPriority.phase.displayName)"
    }
}

@MainActor
final class PhaseGradePill: UIView {
    private let label = UILabel()

    init(grade: Grade, label text: any StringProtocol) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let tint = grade.tier.tint
        backgroundColor = tint.withAlphaComponent(0.16)
        layer.cornerRadius = 6
        layer.cornerCurve = .continuous

        label.text = String(text)
        label.font = .systemFont(ofSize: 11, weight: .heavy)
        label.textColor = tint
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: 18),
            widthAnchor.constraint(equalToConstant: 24),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
}

@MainActor
final class MicroChipView: UIView {
    private let icon = UIImageView()
    private let label = UILabel()

    init(symbol: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = DesignSystem.Colors.background
        layer.cornerRadius = 7
        layer.cornerCurve = .continuous

        icon.image = UIImage(
            systemName: symbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 9, weight: .semibold)
        )
        icon.tintColor = DesignSystem.Colors.secondaryLabel
        icon.translatesAutoresizingMaskIntoConstraints = false

        label.font = .systemFont(ofSize: 10, weight: .semibold)
        label.textColor = DesignSystem.Colors.secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [icon, label])
        stack.axis = .horizontal
        stack.spacing = 3
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func setValue(_ value: String) {
        label.text = value
    }
}
