import AVFoundation
import Combine
import UIKit

@MainActor
final class ScorecardViewController: UIViewController {
    enum Context { case fromRecord, fromLibrary }

    var onReanalyze: (() -> Void)?

    private let viewModel: ScorecardViewModel
    private let context: Context
    private var cancellables = Set<AnyCancellable>()
    private var hasAppearedOnce = false

    private lazy var scrollView: UIScrollView = {
        let s = UIScrollView()
        s.translatesAutoresizingMaskIntoConstraints = false
        s.alwaysBounceVertical = true
        s.contentInsetAdjustmentBehavior = .always
        return s
    }()
    private lazy var contentStack: UIStackView = {
        let s = UIStackView()
        s.axis = .vertical
        s.alignment = .fill
        s.spacing = 14
        s.translatesAutoresizingMaskIntoConstraints = false
        return s
    }()

    private lazy var videoHero = ScorecardVideoHeroView()
    private lazy var summaryCard: UIView = {
        let v = UIView()
        v.backgroundColor = DesignSystem.Colors.surface
        v.layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        v.layer.cornerCurve = .continuous
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()
    private lazy var summaryHeaderLabel: UILabel = {
        let l = UILabel()
        l.text = "SUMMARY"
        l.font = .preferredFont(forTextStyle: .caption2).bolded()
        l.textColor = DesignSystem.Colors.tertiaryLabel
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()
    private lazy var summaryLabel: UILabel = {
        let l = UILabel()
        l.font = DesignSystem.Typography.cardBody
        l.textColor = DesignSystem.Colors.label
        l.numberOfLines = 0
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()

    private lazy var metricsStrip = ScorecardMetricsStrip()

    private lazy var phasesCollection: UICollectionView = {
        var config = UICollectionLayoutListConfiguration(appearance: .insetGrouped)
        config.headerMode = .supplementary
        config.backgroundColor = .clear
        let layout = UICollectionViewCompositionalLayout.list(using: config)
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .clear
        cv.translatesAutoresizingMaskIntoConstraints = false
        cv.isScrollEnabled = false
        return cv
    }()
    private lazy var topPriorityCard = TopPriorityCardView()
    private lazy var notesCard = ScorecardNotesCardView()
    private lazy var historyFooter = ScorecardHistoryFooterView()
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
    private lazy var newSwingContainer: UIView = {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.addSubview(newSwingButton)
        NSLayoutConstraint.activate([
            newSwingButton.topAnchor.constraint(equalTo: v.topAnchor, constant: 12),
            newSwingButton.bottomAnchor.constraint(equalTo: v.bottomAnchor),
            newSwingButton.centerXAnchor.constraint(equalTo: v.centerXAnchor),
            newSwingButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 240),
        ])
        return v
    }()

    private var dataSource: UICollectionViewDiffableDataSource<Int, SwingAnalysis.Phase>!
    private var phasesHeight: NSLayoutConstraint?
    private var phaseFrames: [SwingPhase: UIImage] = [:]
    private var phaseFrameLoadTask: Task<Void, Never>?
    private static let phaseRowHeight: CGFloat = 108

    init(session: Session, context: Context = .fromRecord) {
        self.viewModel = ScorecardViewModel(session: session)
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
        newSwingContainer.isHidden = (context == .fromLibrary)

        layoutHierarchy()
        configurePhasesCollection()
        bind()
        wireActions()
        applySession(viewModel.session)
        configureRightBarButtons(session: viewModel.session)
        loadPhaseFrames()
    }

    private func loadPhaseFrames() {
        guard phaseFrames.isEmpty else { return }
        guard let url = viewModel.session.videoFileURL() else { return }
        let phases = viewModel.session.analysis.phases
        guard !phases.isEmpty else { return }
        let times = phases.map { CMTime(value: CMTimeValue(max(0, $0.keyFrameMs)), timescale: 1000) }
        let scale = view.window?.screen.scale ?? UITraitCollection.current.displayScale
        let pxSize = CGSize(
            width: PhaseGradeCell.thumbnailSize.width * scale * 2,
            height: PhaseGradeCell.thumbnailSize.height * scale * 2
        )
        phaseFrameLoadTask?.cancel()
        phaseFrameLoadTask = Task { [weak self] in
            let asset = AVURLAsset(url: url)
            do {
                let frames = try await VideoProcessor.shared.frames(for: asset, at: times, maxSize: pxSize)
                if Task.isCancelled { return }
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    var mapped: [SwingPhase: UIImage] = [:]
                    for (i, phase) in phases.enumerated() where i < frames.count {
                        if let img = frames[i] { mapped[phase.phase] = img }
                    }
                    self.phaseFrames = mapped
                    var snapshot = self.dataSource.snapshot()
                    let visible = phases.filter { snapshot.itemIdentifiers.contains($0) }
                    snapshot.reconfigureItems(visible)
                    self.dataSource.apply(snapshot, animatingDifferences: false)
                }
            } catch {
                AppLogger.warning("scorecard phase frame load failed: \(error)", category: .ui)
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = (context == .fromLibrary)
        navigationController?.setNavigationBarHidden(context == .fromRecord, animated: animated)
        videoHero.play()
        if !hasAppearedOnce {
            hasAppearedOnce = true
            animateStaggeredReveal()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        if context == .fromRecord {
            navigationController?.setNavigationBarHidden(false, animated: animated)
        }
        videoHero.pause()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isMovingFromParent || isBeingDismissed {
            videoHero.cleanup()
            phaseFrameLoadTask?.cancel()
        }
    }

    private func layoutHierarchy() {
        view.addSubview(scrollView)
        scrollView.addSubview(contentStack)

        summaryCard.addSubview(summaryHeaderLabel)
        summaryCard.addSubview(summaryLabel)
        NSLayoutConstraint.activate([
            summaryHeaderLabel.topAnchor.constraint(equalTo: summaryCard.topAnchor, constant: 14),
            summaryHeaderLabel.leadingAnchor.constraint(equalTo: summaryCard.leadingAnchor, constant: 16),
            summaryHeaderLabel.trailingAnchor.constraint(equalTo: summaryCard.trailingAnchor, constant: -16),

            summaryLabel.topAnchor.constraint(equalTo: summaryHeaderLabel.bottomAnchor, constant: 4),
            summaryLabel.leadingAnchor.constraint(equalTo: summaryCard.leadingAnchor, constant: 16),
            summaryLabel.trailingAnchor.constraint(equalTo: summaryCard.trailingAnchor, constant: -16),
            summaryLabel.bottomAnchor.constraint(equalTo: summaryCard.bottomAnchor, constant: -14),
        ])

        let heroContainer = UIView()
        heroContainer.translatesAutoresizingMaskIntoConstraints = false
        heroContainer.addSubview(videoHero)
        NSLayoutConstraint.activate([
            videoHero.topAnchor.constraint(equalTo: heroContainer.topAnchor),
            videoHero.leadingAnchor.constraint(equalTo: heroContainer.leadingAnchor, constant: 16),
            videoHero.trailingAnchor.constraint(equalTo: heroContainer.trailingAnchor, constant: -16),
            videoHero.bottomAnchor.constraint(equalTo: heroContainer.bottomAnchor),
        ])

        let summaryContainer = UIView()
        summaryContainer.translatesAutoresizingMaskIntoConstraints = false
        summaryContainer.addSubview(summaryCard)
        NSLayoutConstraint.activate([
            summaryCard.topAnchor.constraint(equalTo: summaryContainer.topAnchor),
            summaryCard.leadingAnchor.constraint(equalTo: summaryContainer.leadingAnchor, constant: 16),
            summaryCard.trailingAnchor.constraint(equalTo: summaryContainer.trailingAnchor, constant: -16),
            summaryCard.bottomAnchor.constraint(equalTo: summaryContainer.bottomAnchor),
        ])

        let priorityContainer = UIView()
        priorityContainer.translatesAutoresizingMaskIntoConstraints = false
        priorityContainer.addSubview(topPriorityCard)
        NSLayoutConstraint.activate([
            topPriorityCard.topAnchor.constraint(equalTo: priorityContainer.topAnchor),
            topPriorityCard.leadingAnchor.constraint(equalTo: priorityContainer.leadingAnchor, constant: 16),
            topPriorityCard.trailingAnchor.constraint(equalTo: priorityContainer.trailingAnchor, constant: -16),
            topPriorityCard.bottomAnchor.constraint(equalTo: priorityContainer.bottomAnchor),
        ])

        let notesContainer = UIView()
        notesContainer.translatesAutoresizingMaskIntoConstraints = false
        notesContainer.addSubview(notesCard)
        NSLayoutConstraint.activate([
            notesCard.topAnchor.constraint(equalTo: notesContainer.topAnchor),
            notesCard.leadingAnchor.constraint(equalTo: notesContainer.leadingAnchor, constant: 16),
            notesCard.trailingAnchor.constraint(equalTo: notesContainer.trailingAnchor, constant: -16),
            notesCard.bottomAnchor.constraint(equalTo: notesContainer.bottomAnchor),
        ])

        let historyContainer = UIView()
        historyContainer.translatesAutoresizingMaskIntoConstraints = false
        historyContainer.addSubview(historyFooter)
        NSLayoutConstraint.activate([
            historyFooter.topAnchor.constraint(equalTo: historyContainer.topAnchor),
            historyFooter.leadingAnchor.constraint(equalTo: historyContainer.leadingAnchor, constant: 16),
            historyFooter.trailingAnchor.constraint(equalTo: historyContainer.trailingAnchor, constant: -16),
            historyFooter.bottomAnchor.constraint(equalTo: historyContainer.bottomAnchor),
        ])

        contentStack.addArrangedSubview(heroContainer)
        contentStack.addArrangedSubview(summaryContainer)
        contentStack.addArrangedSubview(metricsStrip)
        contentStack.addArrangedSubview(phasesCollection)
        contentStack.addArrangedSubview(priorityContainer)
        contentStack.addArrangedSubview(notesContainer)
        contentStack.addArrangedSubview(historyContainer)
        contentStack.addArrangedSubview(newSwingContainer)

        let phaseCount = CGFloat(viewModel.session.analysis.phases.count)
        phasesHeight = phasesCollection.heightAnchor.constraint(equalToConstant: Self.phaseRowHeight * phaseCount + 56)
        phasesHeight?.isActive = true

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safe.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -32),
            contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])
    }

    private func configurePhasesCollection() {
        phasesCollection.delegate = self
        let registration = UICollectionView.CellRegistration<PhaseGradeCell, SwingAnalysis.Phase> { [weak self] cell, _, phase in
            let frame = self?.phaseFrames[phase.phase]
            let metrics = self?.viewModel.session.poseMetrics ?? .zero
            cell.configure(phase: phase, frame: frame, insight: PhaseInsight.insight(for: phase.phase, metrics: metrics))
        }
        let headerReg = UICollectionView.SupplementaryRegistration<UICollectionViewListCell>(
            elementKind: UICollectionView.elementKindSectionHeader
        ) { headerView, _, _ in
            var content = UIListContentConfiguration.groupedHeader()
            content.text = "PHASE BY PHASE"
            content.textProperties.font = .preferredFont(forTextStyle: .caption2).bolded()
            content.textProperties.color = DesignSystem.Colors.secondaryLabel
            headerView.contentConfiguration = content
        }
        dataSource = UICollectionViewDiffableDataSource<Int, SwingAnalysis.Phase>(collectionView: phasesCollection) { cv, indexPath, phase in
            cv.dequeueConfiguredReusableCell(using: registration, for: indexPath, item: phase)
        }
        dataSource.supplementaryViewProvider = { cv, _, indexPath in
            cv.dequeueConfiguredReusableSupplementary(using: headerReg, for: indexPath)
        }
        var snapshot = NSDiffableDataSourceSnapshot<Int, SwingAnalysis.Phase>()
        snapshot.appendSections([0])
        snapshot.appendItems(
            viewModel.session.analysis.phases.sorted { $0.phase.canonicalOrder < $1.phase.canonicalOrder },
            toSection: 0
        )
        dataSource.apply(snapshot, animatingDifferences: false)
    }

    private func wireActions() {
        notesCard.addAction(UIAction { [weak self] _ in
            self?.presentNoteEditor()
        }, for: .touchUpInside)
        metricsStrip.onInfoTapped = { [weak self] in self?.presentMetricGuide() }
    }

    private func bind() {
        viewModel.sessionPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] session in
                self?.applySession(session)
                self?.configureRightBarButtons(session: session)
            }
            .store(in: &cancellables)

        viewModel.historyPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] delta in
                guard let self else { return }
                guard let delta else {
                    self.historyFooter.isHidden = true
                    return
                }
                let shouldHide = (delta.priorAvgGrade == nil) && self.context == .fromRecord
                self.historyFooter.isHidden = shouldHide
                self.historyFooter.configure(delta: delta, club: self.viewModel.session.club.capitalized)
            }
            .store(in: &cancellables)

        viewModel.errorPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in self?.presentError(message) }
            .store(in: &cancellables)
    }

    private func applySession(_ session: Session) {
        videoHero.configure(session: session)
        summaryLabel.text = session.analysis.summary
        let priorityPhaseGrade = session.analysis.phases
            .first(where: { $0.phase == session.analysis.topPriority.phase })?
            .grade ?? session.analysis.overallGrade
        topPriorityCard.configure(priority: session.analysis.topPriority, phaseGrade: priorityPhaseGrade)
        metricsStrip.configure(metrics: session.poseMetrics)
        notesCard.configure(note: session.note)
    }

    private func configureRightBarButtons(session: Session) {
        guard context == .fromLibrary else {
            navigationItem.rightBarButtonItems = nil
            return
        }
        let favoriteImage = UIImage(systemName: session.isFavorite ? "star.fill" : "star")
        let favoriteAction = UIAction(image: favoriteImage) { [weak self] _ in
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            self?.viewModel.toggleFavorite()
        }
        let favoriteItem = UIBarButtonItem(primaryAction: favoriteAction)
        favoriteItem.tintColor = session.isFavorite ? DesignSystem.Colors.warning : view.tintColor

        let shareItem = UIBarButtonItem(
            image: UIImage(systemName: "square.and.arrow.up"),
            primaryAction: UIAction { [weak self] _ in self?.shareScorecard() }
        )
        navigationItem.rightBarButtonItems = [shareItem, favoriteItem]
    }

    private func presentNoteEditor() {
        let editor = ScorecardNoteEditorViewController(initialNote: viewModel.session.note)
        editor.onSave = { [weak self] value in self?.viewModel.saveNote(value) }
        let nav = UINavigationController(rootViewController: editor)
        nav.modalPresentationStyle = .pageSheet
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    private func presentMetricGuide() {
        let guide = MetricGuideViewController(metrics: viewModel.session.poseMetrics)
        let nav = UINavigationController(rootViewController: guide)
        nav.modalPresentationStyle = .pageSheet
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    private func shareScorecard() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let image = ScorecardShareRenderer.image(for: viewModel.session)
        var items: [Any] = [image]
        if let url = viewModel.session.videoFileURL() {
            items.append(url)
        }
        let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
        activity.popoverPresentationController?.barButtonItem = navigationItem.rightBarButtonItems?.first
        present(activity, animated: true)
    }

    private func presentError(_ message: String) {
        let alert = UIAlertController(title: "Something went wrong", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    private func animateStaggeredReveal() {
        let revealOrder: [UIView] = [summaryCard, metricsStrip, phasesCollection, topPriorityCard, notesCard, historyFooter]
        for (idx, item) in revealOrder.enumerated() {
            item.alpha = 0
            item.transform = CGAffineTransform(translationX: 0, y: 12)
            UIView.animate(
                withDuration: 0.5,
                delay: 0.08 * Double(idx) + 0.12,
                usingSpringWithDamping: 0.85,
                initialSpringVelocity: 0.4,
                options: [.allowUserInteraction]
            ) {
                item.alpha = 1
                item.transform = .identity
            }
        }
    }

    fileprivate func presentPhaseDetail(startingAt index: Int) {
        let sortedPhases = viewModel.session.analysis.phases
            .sorted { $0.phase.canonicalOrder < $1.phase.canonicalOrder }
        let metrics = viewModel.session.poseMetrics
        let priority = viewModel.session.analysis.topPriority
        let models = sortedPhases.map { phase in
            PhaseDetailViewController.Model(
                phase: phase,
                frame: phaseFrames[phase.phase],
                insight: PhaseInsight.insight(for: phase.phase, metrics: metrics),
                isTopPriority: phase.phase == priority.phase,
                topPriority: phase.phase == priority.phase ? priority : nil,
                club: viewModel.session.club
            )
        }
        let pageVC = PhaseDetailPageViewController(models: models, startingIndex: index)
        present(pageVC, animated: true)
    }
}

extension ScorecardViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        UISelectionFeedbackGenerator().selectionChanged()
        presentPhaseDetail(startingAt: indexPath.item)
    }
}
