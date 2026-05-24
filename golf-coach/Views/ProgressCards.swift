import UIKit

@MainActor
class ProgressCardContainer: UIView {
    let headerLabel = UILabel()
    let contentStack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = DesignSystem.Colors.surface
        layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        layer.cornerCurve = .continuous

        headerLabel.font = .preferredFont(forTextStyle: .caption2).bolded()
        headerLabel.textColor = DesignSystem.Colors.tertiaryLabel
        headerLabel.translatesAutoresizingMaskIntoConstraints = false

        contentStack.axis = .vertical
        contentStack.alignment = .fill
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(headerLabel)
        addSubview(contentStack)

        NSLayoutConstraint.activate([
            headerLabel.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            headerLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            headerLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),

            contentStack.topAnchor.constraint(equalTo: headerLabel.bottomAnchor, constant: 8),
            contentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            contentStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
}

@MainActor
final class ProgressHeroCard: ProgressCardContainer {
    private let countLabel = UILabel()
    private let countCaption = UILabel()
    private let gradeBadge = GradeBadgeView(size: 56)
    private let deltaLabel = UILabel()
    private let clubLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        headerLabel.text = "THIS PERIOD"

        countLabel.font = UIFont.systemFont(ofSize: 36, weight: .bold, width: .standard).rounded()
        countLabel.textColor = DesignSystem.Colors.label

        countCaption.font = .preferredFont(forTextStyle: .footnote)
        countCaption.textColor = DesignSystem.Colors.secondaryLabel

        deltaLabel.font = .preferredFont(forTextStyle: .footnote).bolded()

        clubLabel.font = .preferredFont(forTextStyle: .caption1)
        clubLabel.textColor = DesignSystem.Colors.secondaryLabel

        let textStack = UIStackView(arrangedSubviews: [countLabel, countCaption, deltaLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.alignment = .leading

        let topRow = UIStackView(arrangedSubviews: [textStack, gradeBadge])
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.distribution = .equalSpacing

        contentStack.addArrangedSubview(topRow)
        contentStack.addArrangedSubview(clubLabel)
    }

    func configure(insights: ProgressInsights) {
        countLabel.text = "\(insights.sessionCount)"
        countCaption.text = insights.sessionCount == 1 ? "swing" : "swings"
        if let grade = insights.avgGrade {
            gradeBadge.isHidden = false
            gradeBadge.configure(grade: grade)
        } else {
            gradeBadge.isHidden = true
        }
        configureDelta(insights.weekDelta)
        if let club = insights.mostPlayedClub {
            clubLabel.text = "Most played: \(club)"
            clubLabel.isHidden = false
        } else {
            clubLabel.isHidden = true
        }
    }

    private func configureDelta(_ delta: Int) {
        if delta > 0 {
            deltaLabel.text = "↑ \(delta) more than last week"
            deltaLabel.textColor = DesignSystem.Colors.success
        } else if delta < 0 {
            deltaLabel.text = "↓ \(abs(delta)) fewer than last week"
            deltaLabel.textColor = DesignSystem.Colors.warning
        } else {
            deltaLabel.text = "Same as last week"
            deltaLabel.textColor = DesignSystem.Colors.tertiaryLabel
        }
    }
}

@MainActor
final class ProgressTrendChartCard: ProgressCardContainer {
    private let chartView = TrendChartView()
    private let emptyLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        headerLabel.text = "GRADE TREND"

        chartView.translatesAutoresizingMaskIntoConstraints = false
        chartView.heightAnchor.constraint(equalToConstant: 170).isActive = true

        emptyLabel.font = .preferredFont(forTextStyle: .footnote)
        emptyLabel.textColor = DesignSystem.Colors.tertiaryLabel
        emptyLabel.text = "Need at least 2 swings to chart a trend."
        emptyLabel.numberOfLines = 0
        emptyLabel.textAlignment = .center

        contentStack.addArrangedSubview(chartView)
        contentStack.addArrangedSubview(emptyLabel)
    }

    func configure(insights: ProgressInsights) {
        let points = insights.trendByDate
        let hasEnough = points.count >= 2
        chartView.isHidden = !hasEnough
        emptyLabel.isHidden = hasEnough
        if hasEnough {
            chartView.trendPoints = points
        }
    }
}

@MainActor
final class TrendChartView: UIView {
    var trendPoints: [ProgressInsights.TrendPoint] = [] {
        didSet { setNeedsLayout() }
    }

    private let lineLayer = CAShapeLayer()
    private let fillShapeLayer = CAShapeLayer()
    private let gridLayer = CAShapeLayer()
    private let dotsLayer = CALayer()
    private let yALabel = UILabel()
    private let yCLabel = UILabel()
    private let yFLabel = UILabel()
    private let startLabel = UILabel()
    private let endLabel = UILabel()

    private let chartPadding = UIEdgeInsets(top: 8, left: 28, bottom: 26, right: 6)

    override init(frame: CGRect) {
        super.init(frame: frame)
        gridLayer.fillColor = nil
        gridLayer.strokeColor = UIColor.separator.withAlphaComponent(0.4).cgColor
        gridLayer.lineWidth = 0.5
        gridLayer.lineDashPattern = [3, 3]
        layer.addSublayer(gridLayer)

        fillShapeLayer.strokeColor = nil
        fillShapeLayer.fillColor = DesignSystem.Colors.accent.withAlphaComponent(0.15).cgColor
        layer.addSublayer(fillShapeLayer)

        lineLayer.fillColor = nil
        lineLayer.strokeColor = DesignSystem.Colors.accent.cgColor
        lineLayer.lineWidth = 2.5
        lineLayer.lineJoin = .round
        lineLayer.lineCap = .round
        layer.addSublayer(lineLayer)

        layer.addSublayer(dotsLayer)

        let axisFont = UIFont.preferredFont(forTextStyle: .caption2)
        let axisColor = DesignSystem.Colors.tertiaryLabel
        for (label, text) in [(yALabel, "A"), (yCLabel, "C"), (yFLabel, "F")] {
            label.font = axisFont
            label.textColor = axisColor
            label.textAlignment = .right
            label.text = text
            addSubview(label)
        }
        for label in [startLabel, endLabel] {
            label.font = axisFont
            label.textColor = axisColor
            addSubview(label)
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let chartRect = bounds.inset(by: chartPadding)
        guard chartRect.width > 0, chartRect.height > 0 else { return }

        let labelHeight: CGFloat = 14
        let labelWidth: CGFloat = 22
        yALabel.frame = CGRect(x: 0, y: chartRect.minY - labelHeight / 2, width: labelWidth, height: labelHeight)
        yCLabel.frame = CGRect(x: 0, y: chartRect.midY - labelHeight / 2, width: labelWidth, height: labelHeight)
        yFLabel.frame = CGRect(x: 0, y: chartRect.maxY - labelHeight / 2, width: labelWidth, height: labelHeight)

        let gridPath = UIBezierPath()
        for fraction in [0.0, 0.5, 1.0] {
            let y = chartRect.minY + chartRect.height * fraction
            gridPath.move(to: CGPoint(x: chartRect.minX, y: y))
            gridPath.addLine(to: CGPoint(x: chartRect.maxX, y: y))
        }
        gridLayer.path = gridPath.cgPath

        let fmt = DateFormatter()
        fmt.dateFormat = "MMM d"
        if let first = trendPoints.first, let last = trendPoints.last {
            startLabel.text = fmt.string(from: first.date)
            endLabel.text = fmt.string(from: last.date)
            startLabel.sizeToFit()
            endLabel.sizeToFit()
            startLabel.frame.origin = CGPoint(x: chartRect.minX, y: chartRect.maxY + 6)
            endLabel.frame.origin = CGPoint(
                x: chartRect.maxX - endLabel.frame.width,
                y: chartRect.maxY + 6
            )
            startLabel.isHidden = false
            endLabel.isHidden = trendPoints.count < 2
        } else {
            startLabel.isHidden = true
            endLabel.isHidden = true
        }

        guard trendPoints.count >= 2 else {
            lineLayer.path = nil
            fillShapeLayer.path = nil
            dotsLayer.sublayers?.forEach { $0.removeFromSuperlayer() }
            return
        }

        let xMin = trendPoints.first!.date.timeIntervalSince1970
        let xMax = trendPoints.last!.date.timeIntervalSince1970
        let xRange = max(1, xMax - xMin)
        let maxGradeValue = Double(Grade.f.sortOrder)

        let cgPoints: [CGPoint] = trendPoints.map { point in
            let xNorm = xRange > 0 ? (point.date.timeIntervalSince1970 - xMin) / xRange : 0.5
            let yNorm = point.gradeValue / maxGradeValue
            let x = chartRect.minX + CGFloat(xNorm) * chartRect.width
            let y = chartRect.maxY - CGFloat(yNorm) * chartRect.height
            return CGPoint(x: x, y: y)
        }

        let linePath = UIBezierPath()
        linePath.move(to: cgPoints[0])
        for i in 1..<cgPoints.count {
            let prev = cgPoints[i - 1]
            let curr = cgPoints[i]
            let mid = CGPoint(x: (prev.x + curr.x) / 2, y: (prev.y + curr.y) / 2)
            linePath.addQuadCurve(to: mid, controlPoint: prev)
        }
        linePath.addLine(to: cgPoints.last!)
        lineLayer.path = linePath.cgPath

        let fillPath = linePath.copy() as! UIBezierPath
        fillPath.addLine(to: CGPoint(x: cgPoints.last!.x, y: chartRect.maxY))
        fillPath.addLine(to: CGPoint(x: cgPoints.first!.x, y: chartRect.maxY))
        fillPath.close()
        fillShapeLayer.path = fillPath.cgPath

        dotsLayer.sublayers?.forEach { $0.removeFromSuperlayer() }
        for (idx, p) in cgPoints.enumerated() {
            let dot = CAShapeLayer()
            let size: CGFloat = 6
            dot.path = UIBezierPath(
                ovalIn: CGRect(x: p.x - size / 2, y: p.y - size / 2, width: size, height: size)
            ).cgPath
            dot.fillColor = trendPoints[idx].grade.tier.tint.cgColor
            dot.strokeColor = UIColor.systemBackground.cgColor
            dot.lineWidth = 1
            dotsLayer.addSublayer(dot)
        }
    }
}

@MainActor
final class ProgressPhaseBreakdownCard: ProgressCardContainer {
    private var rows: [PhaseBreakdownRow] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        headerLabel.text = "BY PHASE"
    }

    func configure(insights: ProgressInsights) {
        let needed = insights.phaseAvgs.count
        while rows.count < needed {
            let row = PhaseBreakdownRow()
            contentStack.addArrangedSubview(row)
            rows.append(row)
        }
        for (i, row) in rows.enumerated() {
            if i < insights.phaseAvgs.count {
                row.isHidden = false
                row.configure(with: insights.phaseAvgs[i])
            } else {
                row.isHidden = true
            }
        }
    }
}

@MainActor
final class PhaseBreakdownRow: UIView {
    private let phaseLabel = UILabel()
    private let gradeLabel = UILabel()
    private let track = UIView()
    private let fill = UIView()
    private var fillWidthConstraint: NSLayoutConstraint?

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        phaseLabel.font = .preferredFont(forTextStyle: .footnote).bolded()
        phaseLabel.textColor = DesignSystem.Colors.label
        phaseLabel.translatesAutoresizingMaskIntoConstraints = false

        gradeLabel.font = UIFont.monospacedDigitSystemFont(
            ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize,
            weight: .semibold
        )
        gradeLabel.textAlignment = .right
        gradeLabel.translatesAutoresizingMaskIntoConstraints = false

        track.backgroundColor = DesignSystem.Colors.separator.withAlphaComponent(0.25)
        track.layer.cornerRadius = 4
        track.layer.cornerCurve = .continuous
        track.translatesAutoresizingMaskIntoConstraints = false

        fill.layer.cornerRadius = 4
        fill.layer.cornerCurve = .continuous
        fill.translatesAutoresizingMaskIntoConstraints = false
        track.addSubview(fill)

        let fillWidth = fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: 0)
        fillWidthConstraint = fillWidth

        addSubview(phaseLabel)
        addSubview(track)
        addSubview(gradeLabel)

        NSLayoutConstraint.activate([
            phaseLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            phaseLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            phaseLabel.widthAnchor.constraint(equalToConstant: 86),

            gradeLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            gradeLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            gradeLabel.widthAnchor.constraint(equalToConstant: 32),

            track.leadingAnchor.constraint(equalTo: phaseLabel.trailingAnchor, constant: 12),
            track.trailingAnchor.constraint(equalTo: gradeLabel.leadingAnchor, constant: -12),
            track.centerYAnchor.constraint(equalTo: centerYAnchor),
            track.heightAnchor.constraint(equalToConstant: 8),

            fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            fill.topAnchor.constraint(equalTo: track.topAnchor),
            fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
            fillWidth,

            heightAnchor.constraint(equalToConstant: 30),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(with avg: ProgressInsights.PhaseAverage) {
        phaseLabel.text = avg.phase.displayName
        gradeLabel.text = avg.avgGrade.rawValue
        gradeLabel.textColor = avg.avgGrade.tier.tint
        fill.backgroundColor = avg.avgGrade.tier.tint
        fillWidthConstraint?.isActive = false
        let new = fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: max(0.03, CGFloat(avg.normalized)))
        new.isActive = true
        fillWidthConstraint = new
    }
}

@MainActor
final class ProgressFocusCard: ProgressCardContainer {
    private let phaseLabel = UILabel()
    private let summaryLabel = UILabel()
    private let faultLabel = UILabel()
    private let drillLabel = UILabel()
    private let emptyLabel = UILabel()
    private let stripe = UIView()
    private let body = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        headerLabel.text = "FOCUS"

        body.translatesAutoresizingMaskIntoConstraints = false
        body.backgroundColor = DesignSystem.Colors.accent.withAlphaComponent(0.10)
        body.layer.cornerRadius = 12
        body.layer.cornerCurve = .continuous

        stripe.translatesAutoresizingMaskIntoConstraints = false
        stripe.backgroundColor = DesignSystem.Colors.accent
        stripe.layer.cornerRadius = 2

        phaseLabel.font = UIFont.systemFont(ofSize: 22, weight: .bold, width: .standard).rounded()
        phaseLabel.textColor = DesignSystem.Colors.label

        summaryLabel.font = .preferredFont(forTextStyle: .footnote)
        summaryLabel.textColor = DesignSystem.Colors.secondaryLabel
        summaryLabel.numberOfLines = 0

        faultLabel.font = .preferredFont(forTextStyle: .subheadline).bolded()
        faultLabel.textColor = DesignSystem.Colors.label
        faultLabel.numberOfLines = 0

        drillLabel.font = .preferredFont(forTextStyle: .footnote)
        drillLabel.textColor = DesignSystem.Colors.secondaryLabel
        drillLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [phaseLabel, summaryLabel, faultLabel, drillLabel])
        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false

        body.addSubview(stripe)
        body.addSubview(stack)
        NSLayoutConstraint.activate([
            stripe.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 14),
            stripe.topAnchor.constraint(equalTo: body.topAnchor, constant: 14),
            stripe.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -14),
            stripe.widthAnchor.constraint(equalToConstant: 3),

            stack.leadingAnchor.constraint(equalTo: stripe.trailingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -14),
            stack.topAnchor.constraint(equalTo: body.topAnchor, constant: 14),
            stack.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -14),
        ])

        emptyLabel.font = .preferredFont(forTextStyle: .footnote)
        emptyLabel.textColor = DesignSystem.Colors.tertiaryLabel
        emptyLabel.numberOfLines = 0
        emptyLabel.text = "Need 5+ recent swings before we can call out a pattern."

        contentStack.addArrangedSubview(body)
        contentStack.addArrangedSubview(emptyLabel)
    }

    func configure(insights: ProgressInsights) {
        if let p = insights.dominantPriority {
            body.isHidden = false
            emptyLabel.isHidden = true
            phaseLabel.text = p.phase.displayName
            summaryLabel.text = "Flagged in \(p.countInRecent) of your last \(p.totalRecent) swings."
            faultLabel.text = p.suggestedFault
            drillLabel.text = "Drill — \(p.suggestedDrill)"
        } else {
            body.isHidden = true
            emptyLabel.isHidden = false
        }
    }
}

@MainActor
final class ProgressMetricsCard: ProgressCardContainer {
    private var rows: [MetricMovementRow] = []
    private let emptyLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        headerLabel.text = "METRICS"
        emptyLabel.font = .preferredFont(forTextStyle: .footnote)
        emptyLabel.textColor = DesignSystem.Colors.tertiaryLabel
        emptyLabel.numberOfLines = 0
        emptyLabel.text = "Need 3+ swings with pose data to compare metric movement."
        contentStack.addArrangedSubview(emptyLabel)
    }

    func configure(insights: ProgressInsights) {
        let movements = insights.metricMovements
        emptyLabel.isHidden = !movements.isEmpty

        while rows.count < movements.count {
            let row = MetricMovementRow()
            contentStack.insertArrangedSubview(row, at: contentStack.arrangedSubviews.count - 1)
            rows.append(row)
        }
        for (i, row) in rows.enumerated() {
            if i < movements.count {
                row.isHidden = false
                row.configure(with: movements[i])
            } else {
                row.isHidden = true
            }
        }
    }
}

@MainActor
final class MetricMovementRow: UIView {
    private let titleLabel = UILabel()
    private let valueLabel = UILabel()
    private let idealLabel = UILabel()
    private let trendIcon = UIImageView()
    private let trendText = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = .preferredFont(forTextStyle: .footnote).bolded()
        titleLabel.textColor = DesignSystem.Colors.label

        valueLabel.font = UIFont.monospacedDigitSystemFont(
            ofSize: UIFont.preferredFont(forTextStyle: .body).pointSize,
            weight: .semibold
        )
        valueLabel.textColor = DesignSystem.Colors.label

        idealLabel.font = .preferredFont(forTextStyle: .caption2)
        idealLabel.textColor = DesignSystem.Colors.tertiaryLabel

        trendIcon.contentMode = .scaleAspectFit
        trendIcon.setContentHuggingPriority(.required, for: .horizontal)

        trendText.font = .preferredFont(forTextStyle: .caption1).bolded()
        trendText.textAlignment = .right
        trendText.setContentHuggingPriority(.required, for: .horizontal)

        let leftStack = UIStackView(arrangedSubviews: [titleLabel, idealLabel])
        leftStack.axis = .vertical
        leftStack.spacing = 1

        let valueAndTrend = UIStackView(arrangedSubviews: [valueLabel, trendIcon, trendText])
        valueAndTrend.axis = .horizontal
        valueAndTrend.spacing = 6
        valueAndTrend.alignment = .center

        let row = UIStackView(arrangedSubviews: [leftStack, valueAndTrend])
        row.axis = .horizontal
        row.alignment = .center
        row.distribution = .equalSpacing
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            trendIcon.widthAnchor.constraint(equalToConstant: 14),
            trendIcon.heightAnchor.constraint(equalToConstant: 14),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(with movement: ProgressInsights.MetricMovement) {
        titleLabel.text = movement.title
        valueLabel.text = movement.valueText
        idealLabel.text = movement.ideal
        idealLabel.isHidden = (movement.ideal ?? "").isEmpty

        let config = UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        trendIcon.image = UIImage(systemName: movement.trend.symbolName, withConfiguration: config)
        trendIcon.tintColor = color(for: movement.trend)
        trendText.text = movement.trendText
        trendText.textColor = color(for: movement.trend)
        trendIcon.isHidden = movement.trend == .none
        trendText.isHidden = movement.trend == .none
    }

    private func color(for trend: ProgressInsights.MetricMovement.Trend) -> UIColor {
        switch trend {
        case .up: DesignSystem.Colors.success
        case .down: DesignSystem.Colors.warning
        case .steady: DesignSystem.Colors.secondaryLabel
        case .none: DesignSystem.Colors.tertiaryLabel
        }
    }
}
