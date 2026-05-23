import UIKit

@MainActor
final class ScorecardViewController: UIViewController {
    enum Context { case fromRecord, fromLibrary }

    var onReanalyze: (() -> Void)?

    private let analysis: SwingAnalysis
    private let createdAt: Date
    private let context: Context

    private lazy var heroBadge: GradeBadgeView = {
        let badge = GradeBadgeView(size: 76)
        return badge
    }()
    private lazy var heroClubLabel: UILabel = {
        let l = UILabel()
        l.font = DesignSystem.Typography.sectionTitle
        l.textColor = DesignSystem.Colors.label
        l.adjustsFontSizeToFitWidth = true
        l.minimumScaleFactor = 0.7
        l.numberOfLines = 1
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()
    private lazy var heroDateLabel: UILabel = {
        let l = UILabel()
        l.font = .preferredFont(forTextStyle: .footnote)
        l.textColor = DesignSystem.Colors.secondaryLabel
        l.numberOfLines = 1
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()
    private lazy var heroSummary: UILabel = {
        let l = UILabel()
        l.font = .preferredFont(forTextStyle: .subheadline)
        l.textColor = DesignSystem.Colors.secondaryLabel
        l.numberOfLines = 0
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()
    private lazy var heroCard: UIView = {
        let v = UIView()
        v.backgroundColor = DesignSystem.Colors.surface
        v.layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        v.layer.cornerCurve = .continuous
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()
    private lazy var phasesCollection: UICollectionView = {
        var config = UICollectionLayoutListConfiguration(appearance: .insetGrouped)
        config.headerMode = .none
        config.backgroundColor = .clear
        let layout = UICollectionViewCompositionalLayout.list(using: config)
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .clear
        cv.translatesAutoresizingMaskIntoConstraints = false
        cv.isScrollEnabled = false
        return cv
    }()
    private lazy var topPriorityCard = TopPriorityCardView()
    private lazy var newSwingButton: UIButton = {
        var c = UIButton.Configuration.borderedProminent()
        c.title = "Record another swing"
        c.image = UIImage(systemName: "figure.golf")
        c.imagePadding = 8
        c.cornerStyle = .large
        c.baseBackgroundColor = DesignSystem.Colors.accent
        let b = UIButton(configuration: c, primaryAction: UIAction { [weak self] _ in
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            self?.onReanalyze?()
        })
        b.translatesAutoresizingMaskIntoConstraints = false
        b.heightAnchor.constraint(equalToConstant: 52).isActive = true
        return b
    }()

    private var dataSource: UICollectionViewDiffableDataSource<Int, SwingAnalysis.Phase>!

    init(analysis: SwingAnalysis, createdAt: Date = .now, context: Context = .fromRecord) {
        self.analysis = analysis
        self.createdAt = createdAt
        self.context = context
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.background
        title = "Scorecard"
        navigationItem.hidesBackButton = (context == .fromRecord)
        navigationItem.largeTitleDisplayMode = .never
        newSwingButton.isHidden = (context == .fromLibrary)

        configureHero()
        configureCollection()

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        let content = UIView()
        content.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(content)
        content.addSubview(heroCard)
        content.addSubview(phasesCollection)
        content.addSubview(topPriorityCard)
        content.addSubview(newSwingButton)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),

            heroCard.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            heroCard.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            heroCard.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),

            phasesCollection.topAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: 8),
            phasesCollection.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            phasesCollection.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            phasesCollection.heightAnchor.constraint(equalToConstant: 78 * CGFloat(analysis.phases.count) + 24),

            topPriorityCard.topAnchor.constraint(equalTo: phasesCollection.bottomAnchor, constant: 4),
            topPriorityCard.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            topPriorityCard.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),

            newSwingButton.topAnchor.constraint(equalTo: topPriorityCard.bottomAnchor, constant: 24),
            newSwingButton.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            newSwingButton.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -32),
            newSwingButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),
        ])

        topPriorityCard.configure(with: analysis.topPriority)
        animateReveal()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = (context == .fromLibrary)
        navigationController?.setNavigationBarHidden(context == .fromRecord, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        if context == .fromRecord {
            navigationController?.setNavigationBarHidden(false, animated: animated)
        }
    }

    private func configureHero() {
        heroBadge.configure(grade: analysis.overallGrade)
        heroClubLabel.text = analysis.club.capitalized
        heroDateLabel.text = Self.relativeDate.localizedString(for: createdAt, relativeTo: .now).capitalized
        heroSummary.text = analysis.summary

        let titleStack = UIStackView(arrangedSubviews: [heroClubLabel, heroDateLabel])
        titleStack.axis = .vertical
        titleStack.spacing = 2
        titleStack.alignment = .leading
        titleStack.translatesAutoresizingMaskIntoConstraints = false

        let topRow = UIStackView(arrangedSubviews: [heroBadge, titleStack])
        topRow.axis = .horizontal
        topRow.spacing = 14
        topRow.alignment = .center
        topRow.translatesAutoresizingMaskIntoConstraints = false

        let column = UIStackView(arrangedSubviews: [topRow, heroSummary])
        column.axis = .vertical
        column.spacing = 14
        column.alignment = .fill
        column.translatesAutoresizingMaskIntoConstraints = false
        heroCard.addSubview(column)

        NSLayoutConstraint.activate([
            column.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 16),
            column.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -16),
            column.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 16),
            column.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: -16),
        ])
    }

    private static let relativeDate: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f
    }()

    private func configureCollection() {
        let registration = UICollectionView.CellRegistration<PhaseGradeCell, SwingAnalysis.Phase> { cell, _, phase in
            cell.configure(with: phase)
        }
        dataSource = UICollectionViewDiffableDataSource<Int, SwingAnalysis.Phase>(collectionView: phasesCollection) { cv, indexPath, phase in
            cv.dequeueConfiguredReusableCell(using: registration, for: indexPath, item: phase)
        }
        var snapshot = NSDiffableDataSourceSnapshot<Int, SwingAnalysis.Phase>()
        snapshot.appendSections([0])
        snapshot.appendItems(analysis.phases.sorted(by: { $0.phase.canonicalOrder < $1.phase.canonicalOrder }), toSection: 0)
        dataSource.apply(snapshot, animatingDifferences: false)
    }

    private func animateReveal() {
        heroBadge.transform = CGAffineTransform(scaleX: 0.6, y: 0.6)
        heroBadge.alpha = 0
        UIView.animate(
            withDuration: 0.7,
            delay: 0.1,
            usingSpringWithDamping: 0.55,
            initialSpringVelocity: 0.3,
            options: [.allowUserInteraction]
        ) {
            self.heroBadge.transform = .identity
            self.heroBadge.alpha = 1
        }
    }
}
