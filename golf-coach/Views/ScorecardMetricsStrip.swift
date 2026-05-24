import UIKit

@MainActor
final class ScorecardMetricsStrip: UIView {
    var onInfoTapped: (() -> Void)?

    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let captionLabel = UILabel()
    private let infoButton = UIButton(configuration: .plain())
    private let headerRow = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false

        captionLabel.text = "METRICS"
        captionLabel.font = .preferredFont(forTextStyle: .caption2).bolded()
        captionLabel.textColor = DesignSystem.Colors.tertiaryLabel

        var info = UIButton.Configuration.plain()
        info.image = UIImage(
            systemName: "info.circle",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        )
        info.baseForegroundColor = DesignSystem.Colors.accent
        info.contentInsets = .zero
        infoButton.configuration = info
        infoButton.translatesAutoresizingMaskIntoConstraints = false
        infoButton.addAction(UIAction { [weak self] _ in self?.onInfoTapped?() }, for: .touchUpInside)

        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 6
        headerRow.translatesAutoresizingMaskIntoConstraints = false
        headerRow.addArrangedSubview(captionLabel)
        headerRow.addArrangedSubview(UIView())
        headerRow.addArrangedSubview(infoButton)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.alwaysBounceHorizontal = true
        scrollView.contentInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)

        stack.axis = .horizontal
        stack.spacing = 10
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        addSubview(headerRow)
        addSubview(scrollView)

        NSLayoutConstraint.activate([
            headerRow.topAnchor.constraint(equalTo: topAnchor),
            headerRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            headerRow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),

            scrollView.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 8),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            scrollView.heightAnchor.constraint(equalToConstant: 96),

            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(metrics: PoseMetrics) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let entries = MetricEntry.from(metrics: metrics)
        if entries.isEmpty {
            isHidden = true
            return
        }
        isHidden = false
        for entry in entries {
            let tile = ScorecardMetricTile(entry: entry)
            stack.addArrangedSubview(tile)
        }
    }
}

struct MetricEntry {
    let symbol: String
    let caption: String
    let value: String
    let tint: UIColor
    let detail: String

    static func from(metrics: PoseMetrics) -> [MetricEntry] {
        var result: [MetricEntry] = []
        if metrics.tempoMs > 0 {
            result.append(MetricEntry(
                symbol: "timer",
                caption: "TOTAL",
                value: String(format: "%.2fs", Double(metrics.tempoMs) / 1000.0),
                tint: DesignSystem.Colors.accent,
                detail: "Total swing time from address to impact."
            ))
        }
        if metrics.backswingMs > 0 {
            result.append(MetricEntry(
                symbol: "arrow.up.right",
                caption: "BACKSWING",
                value: String(format: "%.2fs", Double(metrics.backswingMs) / 1000.0),
                tint: DesignSystem.Colors.accent,
                detail: "Time from address to the top of the backswing. Smoother swings stay around 0.7–0.9s."
            ))
        }
        if metrics.downswingMs > 0 {
            result.append(MetricEntry(
                symbol: "arrow.down.right",
                caption: "DOWNSWING",
                value: String(format: "%.2fs", Double(metrics.downswingMs) / 1000.0),
                tint: DesignSystem.Colors.accent,
                detail: "Time from the top of the backswing to impact. Tour pros are typically 0.23–0.27s."
            ))
        }
        if metrics.backswingDownswingRatio > 0 {
            result.append(MetricEntry(
                symbol: "arrow.left.arrow.right",
                caption: "RATIO",
                value: String(format: "%.1f:1", metrics.backswingDownswingRatio),
                tint: DesignSystem.Colors.accent,
                detail: "Backswing-to-downswing tempo ratio. Pros average ~3:1."
            ))
        }
        if metrics.peakWristSpeedMps > 0 {
            result.append(MetricEntry(
                symbol: "speedometer",
                caption: "WRIST SPEED",
                value: String(format: "%.1f m/s", metrics.peakWristSpeedMps),
                tint: DesignSystem.Colors.success,
                detail: "Peak lead-wrist speed during the swing. Higher values indicate more clubhead potential."
            ))
        }
        if metrics.shoulderTurnDeg > 0 {
            result.append(MetricEntry(
                symbol: "figure.golf",
                caption: "SHOULDERS",
                value: "\(Int(metrics.shoulderTurnDeg))°",
                tint: DesignSystem.Colors.success,
                detail: "Shoulder rotation at the top of the backswing. 85–95° is typical for a full swing."
            ))
        }
        if metrics.hipTurnDeg > 0 {
            result.append(MetricEntry(
                symbol: "rotate.right",
                caption: "HIPS",
                value: "\(Int(metrics.hipTurnDeg))°",
                tint: DesignSystem.Colors.success,
                detail: "Hip rotation at the top of the backswing. ~45° creates good shoulder–hip separation."
            ))
        }
        if metrics.headSwayCm > 0 {
            result.append(MetricEntry(
                symbol: "scope",
                caption: "HEAD SWAY",
                value: String(format: "%.1f cm", metrics.headSwayCm),
                tint: DesignSystem.Colors.warning,
                detail: "Lateral head movement during the swing. Less is steadier; under ~5 cm is excellent."
            ))
        }
        if metrics.planeDeg > 0 {
            result.append(MetricEntry(
                symbol: "ruler",
                caption: "PLANE",
                value: "\(Int(metrics.planeDeg))°",
                tint: DesignSystem.Colors.accent,
                detail: "Swing plane angle relative to the ground."
            ))
        }
        return result
    }
}

@MainActor
final class ScorecardMetricTile: UIView {
    init(entry: MetricEntry) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = DesignSystem.Colors.surface
        layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        layer.cornerCurve = .continuous

        let icon = UIImageView(image: UIImage(
            systemName: entry.symbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        ))
        icon.tintColor = entry.tint
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.setContentHuggingPriority(.required, for: .horizontal)

        let captionLabel = UILabel()
        captionLabel.text = entry.caption
        captionLabel.font = .preferredFont(forTextStyle: .caption2).bolded()
        captionLabel.textColor = DesignSystem.Colors.tertiaryLabel
        captionLabel.translatesAutoresizingMaskIntoConstraints = false

        let valueLabel = UILabel()
        valueLabel.text = entry.value
        valueLabel.font = DesignSystem.Typography.gradeGlyph(28)
        valueLabel.textColor = DesignSystem.Colors.label
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.7
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        let headerRow = UIStackView(arrangedSubviews: [icon, captionLabel])
        headerRow.axis = .horizontal
        headerRow.spacing = 4
        headerRow.alignment = .center
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [headerRow, valueLabel])
        stack.axis = .vertical
        stack.spacing = 6
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            widthAnchor.constraint(greaterThanOrEqualToConstant: 124),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
}

@MainActor
final class MetricGuideViewController: UIViewController {
    private let metrics: PoseMetrics

    init(metrics: PoseMetrics) {
        self.metrics = metrics
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.background
        title = "Metric guide"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            systemItem: .done,
            primaryAction: UIAction { [weak self] _ in
                self?.dismiss(animated: true)
            }
        )

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.alwaysBounceVertical = true
        view.addSubview(scroll)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        for entry in MetricEntry.from(metrics: metrics) {
            stack.addArrangedSubview(makeRow(entry: entry))
        }
        if stack.arrangedSubviews.isEmpty {
            let empty = UILabel()
            empty.text = "No pose metrics were captured for this swing.\n(Older devices skip 3D pose estimation.)"
            empty.font = .preferredFont(forTextStyle: .body)
            empty.textColor = DesignSystem.Colors.secondaryLabel
            empty.numberOfLines = 0
            empty.textAlignment = .center
            empty.translatesAutoresizingMaskIntoConstraints = false
            stack.addArrangedSubview(empty)
        }

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -40),
        ])
    }

    private func makeRow(entry: MetricEntry) -> UIView {
        let card = UIView()
        card.backgroundColor = DesignSystem.Colors.surface
        card.layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        card.layer.cornerCurve = .continuous
        card.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(
            systemName: entry.symbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        ))
        icon.tintColor = entry.tint
        icon.contentMode = .center
        icon.translatesAutoresizingMaskIntoConstraints = false

        let captionLabel = UILabel()
        captionLabel.text = entry.caption
        captionLabel.font = .preferredFont(forTextStyle: .caption2).bolded()
        captionLabel.textColor = DesignSystem.Colors.tertiaryLabel
        captionLabel.translatesAutoresizingMaskIntoConstraints = false

        let valueLabel = UILabel()
        valueLabel.text = entry.value
        valueLabel.font = .preferredFont(forTextStyle: .title2).bolded()
        valueLabel.textColor = DesignSystem.Colors.label
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        let detailLabel = UILabel()
        detailLabel.text = entry.detail
        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.textColor = DesignSystem.Colors.secondaryLabel
        detailLabel.numberOfLines = 0
        detailLabel.translatesAutoresizingMaskIntoConstraints = false

        let headerRow = UIStackView(arrangedSubviews: [icon, captionLabel])
        headerRow.axis = .horizontal
        headerRow.spacing = 6
        headerRow.alignment = .center
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [headerRow, valueLabel, detailLabel])
        stack.axis = .vertical
        stack.spacing = 4
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setCustomSpacing(8, after: valueLabel)

        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
        return card
    }
}
