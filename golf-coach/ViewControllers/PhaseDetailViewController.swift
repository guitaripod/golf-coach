import UIKit

@MainActor
final class PhaseDetailViewController: UIViewController {
    struct Model: Sendable {
        let phase: SwingAnalysis.Phase
        let frame: UIImage?
        let insight: PhaseInsight?
        let isTopPriority: Bool
        let topPriority: SwingAnalysis.TopPriority?
        let club: String
    }

    let model: Model

    private let backgroundFrameView = UIImageView()
    private let frameView = UIImageView()
    private let topGradient = CAGradientLayer()
    private let bottomGradient = CAGradientLayer()
    private let topGradientView = UIView()
    private let bottomGradientView = UIView()
    private let gradePill: GradeGlassBadge
    private let bottomCard = PhaseGlassCard()
    private var overlayViews: [UIView] = []
    private var isDimming = false

    init(model: Model) {
        self.model = model
        self.gradePill = GradeGlassBadge(grade: model.phase.grade)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        layoutHierarchy()
        configureContent()
        attachLongPressGesture()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        topGradient.frame = topGradientView.bounds
        bottomGradient.frame = bottomGradientView.bounds
    }

    private func layoutHierarchy() {
        backgroundFrameView.translatesAutoresizingMaskIntoConstraints = false
        backgroundFrameView.contentMode = .scaleAspectFill
        backgroundFrameView.clipsToBounds = true
        backgroundFrameView.alpha = 0.45

        let backgroundBlur = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
        backgroundBlur.translatesAutoresizingMaskIntoConstraints = false

        frameView.translatesAutoresizingMaskIntoConstraints = false
        frameView.contentMode = .scaleAspectFit
        frameView.clipsToBounds = true

        topGradientView.translatesAutoresizingMaskIntoConstraints = false
        topGradientView.isUserInteractionEnabled = false
        topGradient.colors = [
            UIColor.black.withAlphaComponent(0.4).cgColor,
            UIColor.black.withAlphaComponent(0.0).cgColor,
        ]
        topGradient.startPoint = CGPoint(x: 0.5, y: 0)
        topGradient.endPoint = CGPoint(x: 0.5, y: 1)
        topGradientView.layer.addSublayer(topGradient)

        bottomGradientView.translatesAutoresizingMaskIntoConstraints = false
        bottomGradientView.isUserInteractionEnabled = false
        bottomGradient.colors = [
            UIColor.black.withAlphaComponent(0.0).cgColor,
            UIColor.black.withAlphaComponent(0.55).cgColor,
        ]
        bottomGradient.startPoint = CGPoint(x: 0.5, y: 0)
        bottomGradient.endPoint = CGPoint(x: 0.5, y: 1)
        bottomGradientView.layer.addSublayer(bottomGradient)

        gradePill.translatesAutoresizingMaskIntoConstraints = false
        bottomCard.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(backgroundFrameView)
        view.addSubview(backgroundBlur)
        view.addSubview(frameView)
        view.addSubview(topGradientView)
        view.addSubview(bottomGradientView)
        view.addSubview(gradePill)
        view.addSubview(bottomCard)

        overlayViews = [topGradientView, bottomGradientView, gradePill, bottomCard]

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            backgroundFrameView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundFrameView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundFrameView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundFrameView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            backgroundBlur.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundBlur.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundBlur.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundBlur.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            frameView.topAnchor.constraint(equalTo: view.topAnchor),
            frameView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            frameView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            frameView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            topGradientView.topAnchor.constraint(equalTo: view.topAnchor),
            topGradientView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topGradientView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topGradientView.heightAnchor.constraint(equalToConstant: 130),

            bottomGradientView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomGradientView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomGradientView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            bottomGradientView.topAnchor.constraint(equalTo: bottomCard.topAnchor, constant: -80),

            gradePill.topAnchor.constraint(equalTo: safe.topAnchor, constant: 10),
            gradePill.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            gradePill.heightAnchor.constraint(equalToConstant: 38),

            bottomCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            bottomCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            bottomCard.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -12),
        ])
    }

    private func configureContent() {
        backgroundFrameView.image = model.frame
        frameView.image = model.frame
        bottomCard.configure(with: model)
    }

    private func attachLongPressGesture() {
        let press = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        press.minimumPressDuration = 0.18
        press.cancelsTouchesInView = false
        press.delegate = self
        view.addGestureRecognizer(press)
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began:
            setOverlaysHidden(true)
        case .ended, .cancelled, .failed:
            setOverlaysHidden(false)
        default:
            break
        }
    }

    private func setOverlaysHidden(_ hidden: Bool) {
        guard isDimming != hidden else { return }
        isDimming = hidden
        if hidden {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
        let bgAlpha: CGFloat = hidden ? 0 : 0.45
        let overlayAlpha: CGFloat = hidden ? 0 : 1
        UIView.animate(
            withDuration: 0.22,
            delay: 0,
            options: [.curveEaseOut, .allowUserInteraction, .beginFromCurrentState]
        ) {
            self.backgroundFrameView.alpha = bgAlpha
            for v in self.overlayViews { v.alpha = overlayAlpha }
        }
    }
}

extension PhaseDetailViewController: UIGestureRecognizerDelegate {
    nonisolated func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }
}

@MainActor
final class GradeGlassBadge: UIView {
    init(grade: Grade) {
        super.init(frame: .zero)
        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
        blur.translatesAutoresizingMaskIntoConstraints = false
        blur.layer.cornerRadius = 19
        blur.layer.cornerCurve = .continuous
        blur.clipsToBounds = true
        addSubview(blur)

        let label = UILabel()
        label.text = grade.rawValue
        label.font = UIFont.systemFont(ofSize: 18, weight: .bold, width: .standard).rounded()
        label.textColor = grade.tier.tint
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        let dot = UIView()
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.backgroundColor = grade.tier.tint
        dot.layer.cornerRadius = 3
        addSubview(dot)

        layer.cornerRadius = 19
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.5
        layer.borderColor = grade.tier.tint.withAlphaComponent(0.35).cgColor

        NSLayoutConstraint.activate([
            blur.topAnchor.constraint(equalTo: topAnchor),
            blur.leadingAnchor.constraint(equalTo: leadingAnchor),
            blur.trailingAnchor.constraint(equalTo: trailingAnchor),
            blur.bottomAnchor.constraint(equalTo: bottomAnchor),

            dot.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            dot.centerYAnchor.constraint(equalTo: centerYAnchor),
            dot.widthAnchor.constraint(equalToConstant: 6),
            dot.heightAnchor.constraint(equalToConstant: 6),

            label.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
}

@MainActor
final class PhaseGlassCard: UIView {
    private let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    private let phaseLabel = UILabel()
    private let definitionLabel = UILabel()
    private let noteLabel = UILabel()
    private let insightRow = PhaseInsightDetailRow()
    private let whyHeader = UILabel()
    private let whyBody = UILabel()
    private let priorityCard = TopPriorityInlineCard()
    private let contentStack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 24
        layer.cornerCurve = .continuous
        clipsToBounds = true
        layer.borderWidth = 0.5
        layer.borderColor = UIColor.white.withAlphaComponent(0.16).cgColor

        blur.translatesAutoresizingMaskIntoConstraints = false
        addSubview(blur)

        phaseLabel.font = UIFont.systemFont(ofSize: 24, weight: .bold, width: .standard).rounded()
        phaseLabel.textColor = .white

        definitionLabel.font = .preferredFont(forTextStyle: .subheadline)
        definitionLabel.textColor = UIColor.white.withAlphaComponent(0.68)
        definitionLabel.numberOfLines = 0

        noteLabel.font = UIFont.preferredFont(forTextStyle: .body).bolded()
        noteLabel.textColor = .white
        noteLabel.numberOfLines = 0

        whyHeader.font = .preferredFont(forTextStyle: .caption2).bolded()
        whyHeader.textColor = UIColor.white.withAlphaComponent(0.55)
        whyHeader.text = "WHY IT MATTERS"
        whyHeader.setContentHuggingPriority(.required, for: .vertical)

        whyBody.font = .preferredFont(forTextStyle: .footnote)
        whyBody.textColor = UIColor.white.withAlphaComponent(0.78)
        whyBody.numberOfLines = 0

        let header = UIStackView(arrangedSubviews: [phaseLabel, definitionLabel])
        header.axis = .vertical
        header.spacing = 4

        let whyStack = UIStackView(arrangedSubviews: [whyHeader, whyBody])
        whyStack.axis = .vertical
        whyStack.spacing = 4

        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.alignment = .fill
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.addArrangedSubview(header)
        contentStack.addArrangedSubview(SeparatorLine())
        contentStack.addArrangedSubview(noteLabel)
        contentStack.addArrangedSubview(insightRow)
        contentStack.addArrangedSubview(whyStack)
        contentStack.addArrangedSubview(priorityCard)

        addSubview(contentStack)

        NSLayoutConstraint.activate([
            blur.topAnchor.constraint(equalTo: topAnchor),
            blur.leadingAnchor.constraint(equalTo: leadingAnchor),
            blur.trailingAnchor.constraint(equalTo: trailingAnchor),
            blur.bottomAnchor.constraint(equalTo: bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            contentStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -20),
            contentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(with model: PhaseDetailViewController.Model) {
        phaseLabel.text = model.phase.phase.displayName
        definitionLabel.text = PhaseCoaching.definition(for: model.phase.phase)
        noteLabel.text = "\u{201C}\(model.phase.note)\u{201D}"
        whyBody.text = PhaseCoaching.whyItMatters(for: model.phase.phase)

        if let insight = model.insight {
            insightRow.isHidden = false
            insightRow.configure(insight: insight)
        } else {
            insightRow.isHidden = true
        }

        if model.isTopPriority, let priority = model.topPriority {
            priorityCard.isHidden = false
            priorityCard.configure(priority: priority)
        } else {
            priorityCard.isHidden = true
        }
    }
}

@MainActor
final class SeparatorLine: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor.white.withAlphaComponent(0.12)
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 0.5).isActive = true
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
}

@MainActor
final class PhaseInsightDetailRow: UIView {
    private let dot = UIView()
    private let metricLabel = UILabel()
    private let valueLabel = UILabel()
    private let idealLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false

        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.layer.cornerRadius = 4

        metricLabel.font = .preferredFont(forTextStyle: .caption2).bolded()
        metricLabel.textColor = UIColor.white.withAlphaComponent(0.55)

        valueLabel.font = UIFont.monospacedDigitSystemFont(
            ofSize: UIFont.preferredFont(forTextStyle: .title3).pointSize,
            weight: .bold
        )
        idealLabel.font = .preferredFont(forTextStyle: .footnote)
        idealLabel.textColor = UIColor.white.withAlphaComponent(0.6)

        let topRow = UIStackView(arrangedSubviews: [dot, metricLabel])
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 8

        let valuesRow = UIStackView(arrangedSubviews: [valueLabel, idealLabel])
        valuesRow.axis = .horizontal
        valuesRow.alignment = .firstBaseline
        valuesRow.spacing = 10

        let stack = UIStackView(arrangedSubviews: [topRow, valuesRow])
        stack.axis = .vertical
        stack.spacing = 4
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 8),
            dot.heightAnchor.constraint(equalToConstant: 8),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(insight: PhaseInsight) {
        metricLabel.text = insight.metric.uppercased()
        valueLabel.text = insight.value
        valueLabel.textColor = insight.tier.tint
        idealLabel.text = "· \(insight.ideal)"
        dot.backgroundColor = insight.tier.tint
    }
}

@MainActor
final class TopPriorityInlineCard: UIView {
    private let header = UILabel()
    private let faultLabel = UILabel()
    private let drillLabel = UILabel()
    private let stripe = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = DesignSystem.Colors.accent.withAlphaComponent(0.12)
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous

        stripe.translatesAutoresizingMaskIntoConstraints = false
        stripe.backgroundColor = DesignSystem.Colors.accent
        stripe.layer.cornerRadius = 2

        header.font = .preferredFont(forTextStyle: .caption2).bolded()
        header.textColor = DesignSystem.Colors.accent
        header.text = "TOP PRIORITY"

        faultLabel.font = UIFont.preferredFont(forTextStyle: .subheadline).bolded()
        faultLabel.textColor = .white
        faultLabel.numberOfLines = 0

        drillLabel.font = .preferredFont(forTextStyle: .footnote)
        drillLabel.textColor = UIColor.white.withAlphaComponent(0.78)
        drillLabel.numberOfLines = 0

        let textStack = UIStackView(arrangedSubviews: [header, faultLabel, drillLabel])
        textStack.axis = .vertical
        textStack.spacing = 6
        textStack.alignment = .fill
        textStack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(stripe)
        addSubview(textStack)

        NSLayoutConstraint.activate([
            stripe.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            stripe.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            stripe.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            stripe.widthAnchor.constraint(equalToConstant: 3),

            textStack.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            textStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            textStack.leadingAnchor.constraint(equalTo: stripe.trailingAnchor, constant: 12),
            textStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(priority: SwingAnalysis.TopPriority) {
        faultLabel.text = priority.fault
        drillLabel.text = "Drill — \(priority.drill)"
    }
}
