import Combine
import UIKit

@MainActor
final class ProcessingViewController: UIViewController {
    var onComplete: ((SwingAnalysis, URL, PoseMetrics, String) -> Void)?

    private let viewModel = ProcessingViewModel()
    private let videoURL: URL
    private let poseMetrics: PoseMetrics
    private let club: String
    private var cancellables = Set<AnyCancellable>()
    private var stageRows: [AnalyzeStage: StageRowView] = [:]
    private let stageHaptic = UISelectionFeedbackGenerator()
    private var lastStage: AnalyzeStage = .preparing

    private lazy var titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Analyzing your \(club) swing"
        label.font = DesignSystem.Typography.sectionTitle
        label.numberOfLines = 0
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    private lazy var stagesStack: UIStackView = {
        let v = UIStackView()
        v.axis = .vertical
        v.spacing = 14
        v.alignment = .fill
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()
    private lazy var notesStrip: UILabel = {
        let label = UILabel()
        label.font = DesignSystem.Typography.footnoteMono
        label.textColor = DesignSystem.Colors.secondaryLabel
        label.numberOfLines = 2
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    private lazy var notesContainer: UIView = {
        let v = UIView()
        v.backgroundColor = DesignSystem.Colors.surface
        v.layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()

    init(videoURL: URL, poseMetrics: PoseMetrics, club: String) {
        self.videoURL = videoURL
        self.poseMetrics = poseMetrics
        self.club = club
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.background
        title = "Analyzing"
        navigationItem.hidesBackButton = true
        navigationItem.largeTitleDisplayMode = .never

        for stage in AnalyzeStage.canonicalOrder {
            let row = StageRowView(stage: stage)
            stagesStack.addArrangedSubview(row)
            stageRows[stage] = row
        }
        stageRows[.preparing]?.set(state: .active, progress: 0.1)

        notesContainer.addSubview(notesStrip)
        view.addSubview(titleLabel)
        view.addSubview(stagesStack)
        view.addSubview(notesContainer)
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            stagesStack.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 28),
            stagesStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            stagesStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            notesContainer.topAnchor.constraint(greaterThanOrEqualTo: stagesStack.bottomAnchor, constant: 24),
            notesContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            notesContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            notesContainer.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            notesContainer.heightAnchor.constraint(greaterThanOrEqualToConstant: 70),

            notesStrip.leadingAnchor.constraint(equalTo: notesContainer.leadingAnchor, constant: 12),
            notesStrip.trailingAnchor.constraint(equalTo: notesContainer.trailingAnchor, constant: -12),
            notesStrip.topAnchor.constraint(equalTo: notesContainer.topAnchor, constant: 12),
            notesStrip.bottomAnchor.constraint(equalTo: notesContainer.bottomAnchor, constant: -12),
        ])

        bind()
        viewModel.start(videoURL: videoURL, poseMetrics: poseMetrics, club: club)
        startBreathing()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = false
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = true
    }

    private func startBreathing() {
        stagesStack.layer.removeAllAnimations()
        UIView.animate(
            withDuration: 2.4,
            delay: 0,
            options: [.repeat, .autoreverse, .curveEaseInOut, .allowUserInteraction]
        ) {
            self.stagesStack.transform = CGAffineTransform(scaleX: 1.012, y: 1.012)
        }
    }

    private func bind() {
        viewModel.stagePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] stage, progress in self?.advance(to: stage, progress: progress) }
            .store(in: &cancellables)

        viewModel.liveNotesPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] note in self?.setNotesText(note) }
            .store(in: &cancellables)

        viewModel.resultPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] analysis in self?.finish(with: analysis) }
            .store(in: &cancellables)

        viewModel.failurePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in self?.present(message: message) }
            .store(in: &cancellables)
    }

    private func advance(to stage: AnalyzeStage, progress: Double) {
        if stage != lastStage {
            stageHaptic.selectionChanged()
            lastStage = stage
        }
        for s in AnalyzeStage.canonicalOrder {
            guard let row = stageRows[s] else { continue }
            if s.orderIndex < stage.orderIndex {
                row.set(state: .completed, progress: 1)
            } else if s == stage {
                row.set(state: .active, progress: progress)
            } else {
                row.set(state: .pending, progress: 0)
            }
        }
    }

    private func setNotesText(_ note: String) {
        let oldText = notesStrip.text
        notesStrip.text = note
        if oldText != note {
            UIView.transition(with: notesStrip, duration: 0.18, options: [.transitionCrossDissolve, .allowUserInteraction]) {}
        }
    }

    private func finish(with analysis: SwingAnalysis) {
        stagesStack.layer.removeAllAnimations()
        UIView.animate(withDuration: 0.25) {
            self.stagesStack.transform = .identity
        }
        for s in AnalyzeStage.canonicalOrder {
            stageRows[s]?.set(state: .completed, progress: 1)
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onComplete?(analysis, videoURL, poseMetrics, club)
    }

    private func present(message: String) {
        let alert = UIAlertController(title: "Analysis failed", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Back", style: .default) { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        })
        present(alert, animated: true)
    }
}

@MainActor
final class StageRowView: UIView {
    enum State { case pending, active, completed }

    private let stage: AnalyzeStage
    private let icon = UIImageView()
    private let titleLabel = UILabel()
    private let progressView = UIProgressView(progressViewStyle: .default)

    init(stage: AnalyzeStage) {
        self.stage = stage
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        icon.tintColor = DesignSystem.Colors.tertiaryLabel
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 22, weight: .semibold)
        icon.image = UIImage(systemName: stage.symbol)
        icon.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.text = stage.displayTitle
        titleLabel.font = DesignSystem.Typography.cardTitle
        titleLabel.textColor = DesignSystem.Colors.label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        progressView.translatesAutoresizingMaskIntoConstraints = false
        progressView.progressTintColor = DesignSystem.Colors.accent
        progressView.trackTintColor = DesignSystem.Colors.separator
        progressView.layer.cornerRadius = 2
        progressView.clipsToBounds = true

        addSubview(icon)
        addSubview(titleLabel)
        addSubview(progressView)
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: leadingAnchor),
            icon.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 28),
            icon.heightAnchor.constraint(equalToConstant: 28),

            titleLabel.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            titleLabel.topAnchor.constraint(equalTo: topAnchor),

            progressView.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: trailingAnchor),
            progressView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            progressView.bottomAnchor.constraint(equalTo: bottomAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 4),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func set(state: State, progress: Double) {
        progressView.setProgress(Float(progress), animated: true)
        switch state {
        case .pending:
            icon.removeAllSymbolEffects()
            icon.tintColor = DesignSystem.Colors.tertiaryLabel
            icon.setSymbolImage(UIImage(systemName: stage.symbol) ?? UIImage(), contentTransition: .replace.downUp)
            titleLabel.textColor = DesignSystem.Colors.tertiaryLabel
        case .active:
            icon.tintColor = DesignSystem.Colors.accent
            titleLabel.textColor = DesignSystem.Colors.label
            icon.addSymbolEffect(.pulse, options: .repeat(.continuous))
        case .completed:
            icon.removeAllSymbolEffects()
            icon.tintColor = DesignSystem.Colors.success
            titleLabel.textColor = DesignSystem.Colors.label
            icon.setSymbolImage(UIImage(systemName: "checkmark.circle.fill") ?? UIImage(), contentTransition: .replace.downUp)
            icon.addSymbolEffect(.bounce, options: .nonRepeating)
        }
    }
}
