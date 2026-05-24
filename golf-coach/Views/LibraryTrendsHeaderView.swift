import UIKit

@MainActor
final class LibraryTrendsHeaderView: UIView {
    private let streakNumber = UILabel()
    private let streakUnit = UILabel()
    private let streakCaption = UILabel()
    private let streakIcon = UIImageView()
    private let sparkline = SparklineBars()
    private let sparklineCaption = UILabel()
    private let divider = UIView()
    private let weekChip = TrendChip(symbol: "calendar")
    private let avgChip = TrendChip(symbol: "chart.line.uptrend.xyaxis")
    private let clubChip = TrendChip(symbol: "figure.golf")

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = DesignSystem.Colors.surface
        layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        layer.cornerCurve = .continuous

        streakIcon.image = UIImage(
            systemName: "flame.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        )
        streakIcon.tintColor = DesignSystem.Colors.warning
        streakIcon.translatesAutoresizingMaskIntoConstraints = false
        streakIcon.setContentHuggingPriority(.required, for: .horizontal)

        let streakHeader = UILabel()
        streakHeader.text = "STREAK"
        streakHeader.font = .preferredFont(forTextStyle: .caption2).bolded()
        streakHeader.textColor = DesignSystem.Colors.tertiaryLabel
        streakHeader.translatesAutoresizingMaskIntoConstraints = false

        let streakHeaderRow = UIStackView(arrangedSubviews: [streakIcon, streakHeader])
        streakHeaderRow.axis = .horizontal
        streakHeaderRow.spacing = 4
        streakHeaderRow.alignment = .center
        streakHeaderRow.translatesAutoresizingMaskIntoConstraints = false

        streakNumber.font = DesignSystem.Typography.gradeGlyph(32)
        streakNumber.textColor = DesignSystem.Colors.label
        streakNumber.adjustsFontSizeToFitWidth = true
        streakNumber.minimumScaleFactor = 0.6
        streakNumber.translatesAutoresizingMaskIntoConstraints = false

        streakUnit.font = .preferredFont(forTextStyle: .footnote).bolded()
        streakUnit.textColor = DesignSystem.Colors.secondaryLabel
        streakUnit.text = "d"
        streakUnit.translatesAutoresizingMaskIntoConstraints = false

        let numberRow = UIStackView(arrangedSubviews: [streakNumber, streakUnit])
        numberRow.axis = .horizontal
        numberRow.spacing = 2
        numberRow.alignment = .lastBaseline
        numberRow.translatesAutoresizingMaskIntoConstraints = false

        streakCaption.font = .preferredFont(forTextStyle: .caption2)
        streakCaption.textColor = DesignSystem.Colors.tertiaryLabel
        streakCaption.numberOfLines = 1
        streakCaption.text = "day streak"
        streakCaption.translatesAutoresizingMaskIntoConstraints = false

        let streakColumn = UIStackView(arrangedSubviews: [streakHeaderRow, numberRow, streakCaption])
        streakColumn.axis = .vertical
        streakColumn.alignment = .leading
        streakColumn.spacing = 2
        streakColumn.translatesAutoresizingMaskIntoConstraints = false
        streakColumn.setCustomSpacing(4, after: streakHeaderRow)

        sparklineCaption.text = "LAST 14"
        sparklineCaption.font = .preferredFont(forTextStyle: .caption2).bolded()
        sparklineCaption.textColor = DesignSystem.Colors.tertiaryLabel
        sparklineCaption.translatesAutoresizingMaskIntoConstraints = false

        sparkline.translatesAutoresizingMaskIntoConstraints = false

        let sparkColumn = UIStackView(arrangedSubviews: [sparklineCaption, sparkline])
        sparkColumn.axis = .vertical
        sparkColumn.alignment = .fill
        sparkColumn.spacing = 6
        sparkColumn.translatesAutoresizingMaskIntoConstraints = false

        let topRow = UIStackView(arrangedSubviews: [streakColumn, sparkColumn])
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 16
        topRow.translatesAutoresizingMaskIntoConstraints = false

        divider.backgroundColor = DesignSystem.Colors.separator
        divider.translatesAutoresizingMaskIntoConstraints = false

        let chipsRow = UIStackView(arrangedSubviews: [weekChip, avgChip, clubChip])
        chipsRow.axis = .horizontal
        chipsRow.distribution = .fillEqually
        chipsRow.alignment = .fill
        chipsRow.spacing = 6
        chipsRow.translatesAutoresizingMaskIntoConstraints = false

        let outer = UIStackView(arrangedSubviews: [topRow, divider, chipsRow])
        outer.axis = .vertical
        outer.alignment = .fill
        outer.spacing = 12
        outer.translatesAutoresizingMaskIntoConstraints = false
        outer.setCustomSpacing(10, after: topRow)
        outer.setCustomSpacing(10, after: divider)

        addSubview(outer)

        NSLayoutConstraint.activate([
            outer.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            outer.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            outer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            outer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            sparkline.heightAnchor.constraint(equalToConstant: 44),
            streakColumn.widthAnchor.constraint(greaterThanOrEqualToConstant: 64),
            divider.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(stats: LibraryViewModel.Stats) {
        streakNumber.text = "\(stats.streakDays)"
        streakCaption.text = stats.streakDays == 1 ? "day streak" : "day streak"
        streakIcon.tintColor = stats.streakDays > 0 ? DesignSystem.Colors.warning : DesignSystem.Colors.tertiaryLabel

        sparkline.configure(grades: stats.recentGrades)

        let deltaText: String
        let deltaSymbol: String
        let deltaTint: UIColor
        if stats.weekDelta > 0 {
            deltaText = "+\(stats.weekDelta) vs last wk"
            deltaSymbol = "arrow.up.right"
            deltaTint = DesignSystem.Colors.success
        } else if stats.weekDelta < 0 {
            deltaText = "\(stats.weekDelta) vs last wk"
            deltaSymbol = "arrow.down.right"
            deltaTint = DesignSystem.Colors.danger
        } else {
            deltaText = "Same as last wk"
            deltaSymbol = "equal"
            deltaTint = DesignSystem.Colors.secondaryLabel
        }
        weekChip.configure(
            primary: "\(stats.weekCount)",
            secondary: deltaText,
            symbol: deltaSymbol,
            tint: deltaTint
        )

        if let avg = stats.avgGrade {
            avgChip.configure(
                primary: avg.rawValue,
                secondary: "Avg grade",
                symbol: "chart.line.uptrend.xyaxis",
                tint: avg.tier.tint
            )
        } else {
            avgChip.configure(primary: "—", secondary: "Avg grade", symbol: "chart.line.uptrend.xyaxis", tint: DesignSystem.Colors.secondaryLabel)
        }

        if let club = stats.mostPlayedClub {
            clubChip.configure(
                primary: club,
                secondary: "Most played",
                symbol: "figure.golf",
                tint: DesignSystem.Colors.accent
            )
        } else {
            clubChip.configure(primary: "—", secondary: "Most played", symbol: "figure.golf", tint: DesignSystem.Colors.secondaryLabel)
        }
    }
}

@MainActor
final class SparklineBars: UIView {
    private var grades: [Grade] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        contentMode = .redraw
        isOpaque = false
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(grades: [Grade]) {
        self.grades = grades
        setNeedsDisplay()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard !grades.isEmpty else { return }
        let n = grades.count
        let gap: CGFloat = 3
        let barWidth = max(2, (rect.width - CGFloat(n - 1) * gap) / CGFloat(n))
        let minRatio: CGFloat = 0.18

        for (idx, grade) in grades.enumerated() {
            let x = CGFloat(idx) * (barWidth + gap)
            let invertedScore = CGFloat(10 - grade.sortOrder) / 10.0
            let ratio = max(minRatio, invertedScore)
            let h = rect.height * ratio
            let y = rect.height - h
            let path = UIBezierPath(
                roundedRect: CGRect(x: x, y: y, width: barWidth, height: h),
                byRoundingCorners: [.topLeft, .topRight],
                cornerRadii: CGSize(width: min(2.5, barWidth / 2), height: min(2.5, barWidth / 2))
            )
            grade.tier.tint.setFill()
            path.fill()
        }
    }
}

@MainActor
final class TrendChip: UIView {
    private let iconView = UIImageView()
    private let primaryLabel = UILabel()
    private let secondaryLabel = UILabel()

    init(symbol: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear

        iconView.image = UIImage(
            systemName: symbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        )
        iconView.tintColor = DesignSystem.Colors.accent
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.setContentHuggingPriority(.required, for: .horizontal)

        primaryLabel.font = .preferredFont(forTextStyle: .subheadline).bolded()
        primaryLabel.textColor = DesignSystem.Colors.label
        primaryLabel.adjustsFontSizeToFitWidth = true
        primaryLabel.minimumScaleFactor = 0.7
        primaryLabel.translatesAutoresizingMaskIntoConstraints = false

        secondaryLabel.font = .preferredFont(forTextStyle: .caption2)
        secondaryLabel.textColor = DesignSystem.Colors.tertiaryLabel
        secondaryLabel.numberOfLines = 1
        secondaryLabel.translatesAutoresizingMaskIntoConstraints = false

        let headerRow = UIStackView(arrangedSubviews: [iconView, primaryLabel])
        headerRow.axis = .horizontal
        headerRow.spacing = 4
        headerRow.alignment = .center
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        let column = UIStackView(arrangedSubviews: [headerRow, secondaryLabel])
        column.axis = .vertical
        column.alignment = .leading
        column.spacing = 1
        column.translatesAutoresizingMaskIntoConstraints = false

        addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: topAnchor),
            column.leadingAnchor.constraint(equalTo: leadingAnchor),
            column.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            column.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(primary: String, secondary: String, symbol: String, tint: UIColor) {
        primaryLabel.text = primary
        secondaryLabel.text = secondary
        iconView.image = UIImage(
            systemName: symbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        )
        iconView.tintColor = tint
    }
}
