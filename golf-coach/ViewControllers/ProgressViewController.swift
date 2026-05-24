import Combine
import UIKit

@MainActor
final class ProgressViewController: UIViewController {
    private let viewModel = ProgressViewModel()
    private var cancellables = Set<AnyCancellable>()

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

    private let heroCard = ProgressHeroCard()
    private let trendCard = ProgressTrendChartCard()
    private let phaseCard = ProgressPhaseBreakdownCard()
    private let focusCard = ProgressFocusCard()
    private let metricsCard = ProgressMetricsCard()
    private let filterChipsRow = UIStackView()
    private let emptyView = ProgressEmptyView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.background
        navigationItem.title = "Progress"
        navigationItem.largeTitleDisplayMode = .never
        layoutHierarchy()
        configureFilterChips()
        bind()
        configureRightBarButtons()
        emptyView.onPrimaryAction = { [weak self] in self?.tabBarController?.selectedIndex = 0 }
        viewModel.reload()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        viewModel.reload()
    }

    private func layoutHierarchy() {
        view.addSubview(scrollView)
        scrollView.addSubview(contentStack)
        view.addSubview(emptyView)
        emptyView.translatesAutoresizingMaskIntoConstraints = false
        emptyView.isHidden = true

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safe.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -32),

            emptyView.topAnchor.constraint(equalTo: safe.topAnchor),
            emptyView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emptyView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emptyView.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
        ])

        contentStack.addArrangedSubview(filterChipsRow)
        contentStack.setCustomSpacing(8, after: filterChipsRow)
        contentStack.addArrangedSubview(heroCard)
        contentStack.addArrangedSubview(trendCard)
        contentStack.addArrangedSubview(phaseCard)
        contentStack.addArrangedSubview(focusCard)
        contentStack.addArrangedSubview(metricsCard)
    }

    private func configureFilterChips() {
        filterChipsRow.axis = .horizontal
        filterChipsRow.spacing = 8
        filterChipsRow.alignment = .center
        filterChipsRow.translatesAutoresizingMaskIntoConstraints = false
    }

    private func configureRightBarButtons() {
        let filter = viewModel.clubPublisher.value
        let range = viewModel.timeRangePublisher.value
        let active = filter != nil || range != .last30
        let iconName = active ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle"
        let item = UIBarButtonItem(image: UIImage(systemName: iconName), menu: makeFilterMenu())
        item.tintColor = active ? DesignSystem.Colors.accent : view.tintColor
        navigationItem.rightBarButtonItems = [item]
    }

    private func makeFilterMenu() -> UIMenu {
        let currentClub = viewModel.clubPublisher.value
        let currentRange = viewModel.timeRangePublisher.value

        let timeActions = ProgressViewModel.TimeRange.allCases.map { range in
            UIAction(
                title: range.title,
                image: UIImage(systemName: range.systemImage),
                state: range == currentRange ? .on : .off
            ) { [weak self] _ in self?.viewModel.setTimeRange(range) }
        }
        let timeSection = UIMenu(
            title: "Time range",
            options: [.displayInline, .singleSelection],
            children: timeActions
        )

        let allClubs = UIAction(
            title: "All clubs",
            image: UIImage(systemName: "rectangle.stack"),
            state: currentClub == nil ? .on : .off
        ) { [weak self] _ in self?.viewModel.setClub(nil) }

        let clubActions = viewModel.clubsPublisher.value.map { club in
            UIAction(
                title: club,
                image: UIImage(systemName: "tag"),
                state: currentClub == club ? .on : .off
            ) { [weak self] _ in self?.viewModel.setClub(club) }
        }
        let clubSection = UIMenu(
            title: "Club",
            options: [.displayInline, .singleSelection],
            children: [allClubs] + clubActions
        )

        return UIMenu(children: [timeSection, clubSection])
    }

    private func bind() {
        viewModel.insightsPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] insights in self?.applyInsights(insights) }
            .store(in: &cancellables)

        viewModel.hasAnyDataPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] hasAny in self?.applyEmptyState(hasAny: hasAny) }
            .store(in: &cancellables)

        viewModel.clubsPublisher
            .combineLatest(viewModel.clubPublisher, viewModel.timeRangePublisher)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _, _ in
                guard let self else { return }
                self.configureRightBarButtons()
                self.refreshFilterChips()
            }
            .store(in: &cancellables)

        viewModel.errorPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in self?.presentError(message) }
            .store(in: &cancellables)
    }

    private func applyInsights(_ insights: ProgressInsights?) {
        let hasData = insights != nil
        let cards: [UIView] = [heroCard, trendCard, phaseCard, focusCard, metricsCard]
        for card in cards { card.isHidden = !hasData }
        guard let insights else { return }
        heroCard.configure(insights: insights)
        trendCard.configure(insights: insights)
        phaseCard.configure(insights: insights)
        focusCard.configure(insights: insights)
        metricsCard.configure(insights: insights)
    }

    private func applyEmptyState(hasAny: Bool) {
        emptyView.isHidden = hasAny
        scrollView.isHidden = !hasAny
    }

    private func refreshFilterChips() {
        filterChipsRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let range = viewModel.timeRangePublisher.value
        filterChipsRow.addArrangedSubview(filterChip(text: range.title, systemImage: range.systemImage))
        if let club = viewModel.clubPublisher.value {
            filterChipsRow.addArrangedSubview(filterChip(text: club, systemImage: "tag"))
        } else if !viewModel.clubsPublisher.value.isEmpty {
            filterChipsRow.addArrangedSubview(filterChip(text: "All clubs", systemImage: "rectangle.stack", muted: true))
        }
        filterChipsRow.addArrangedSubview(UIView())
    }

    private func filterChip(text: String, systemImage: String, muted: Bool = false) -> UIView {
        let chip = UIView()
        chip.backgroundColor = muted
            ? DesignSystem.Colors.surface
            : DesignSystem.Colors.accent.withAlphaComponent(0.12)
        chip.layer.cornerRadius = 12
        chip.layer.cornerCurve = .continuous
        chip.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: systemImage))
        icon.tintColor = muted ? DesignSystem.Colors.secondaryLabel : DesignSystem.Colors.accent
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        icon.contentMode = .scaleAspectFit

        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: .caption1).bolded()
        label.textColor = muted ? DesignSystem.Colors.secondaryLabel : DesignSystem.Colors.accent

        let stack = UIStackView(arrangedSubviews: [icon, label])
        stack.axis = .horizontal
        stack.spacing = 6
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        chip.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: chip.topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: chip.bottomAnchor, constant: -6),
            stack.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -10),
            icon.widthAnchor.constraint(equalToConstant: 14),
            icon.heightAnchor.constraint(equalToConstant: 14),
        ])
        return chip
    }

    private func presentError(_ message: String) {
        let alert = UIAlertController(title: "Something went wrong", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

@MainActor
final class ProgressEmptyView: UIView {
    private let icon = UIImageView()
    private let titleLabel = UILabel()
    private let bodyLabel = UILabel()
    private let button = UIButton(configuration: .borderedProminent())
    var onPrimaryAction: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = DesignSystem.Colors.background

        icon.image = UIImage(
            systemName: "chart.line.uptrend.xyaxis",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 48, weight: .regular)
        )
        icon.tintColor = DesignSystem.Colors.tertiaryLabel
        icon.contentMode = .center
        icon.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.text = "Nothing to chart yet"
        titleLabel.font = DesignSystem.Typography.sectionTitle
        titleLabel.textColor = DesignSystem.Colors.label
        titleLabel.textAlignment = .center

        bodyLabel.text = "Record a few swings and your progress will show up here."
        bodyLabel.font = .preferredFont(forTextStyle: .body)
        bodyLabel.textColor = DesignSystem.Colors.secondaryLabel
        bodyLabel.numberOfLines = 0
        bodyLabel.textAlignment = .center

        var config = UIButton.Configuration.borderedProminent()
        config.title = "Record a swing"
        config.image = UIImage(systemName: "figure.golf")
        config.imagePadding = 8
        config.cornerStyle = .large
        config.baseBackgroundColor = DesignSystem.Colors.accent
        button.configuration = config
        button.addAction(UIAction { [weak self] _ in self?.onPrimaryAction?() }, for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [icon, titleLabel, bodyLabel, button])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -32),
            icon.heightAnchor.constraint(equalToConstant: 60),
            button.heightAnchor.constraint(equalToConstant: 48),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
}
