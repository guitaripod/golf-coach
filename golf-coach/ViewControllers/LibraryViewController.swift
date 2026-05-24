import Combine
import UIKit

@MainActor
final class LibraryViewController: UIViewController {
    private let viewModel = LibraryViewModel()
    private var cancellables = Set<AnyCancellable>()
    private var dataSource: UICollectionViewDiffableDataSource<LibrarySection, Session>!
    private var sectionHeaderRegistration: UICollectionView.SupplementaryRegistration<UICollectionViewListCell>!
    private var cellRegistration: UICollectionView.CellRegistration<LibrarySessionCell, Session>!

    private let trendsHeader = LibraryTrendsHeaderView()
    private let trendsContainer = UIView()
    private let filterBar = LibraryFilterBar()
    private let topStack = UIStackView()
    private let emptyView = LibraryEmptyStateView()
    private let refreshControl = UIRefreshControl()

    private lazy var searchController: UISearchController = {
        let s = UISearchController(searchResultsController: nil)
        s.searchResultsUpdater = self
        s.delegate = self
        s.obscuresBackgroundDuringPresentation = false
        s.hidesNavigationBarDuringPresentation = false
        s.searchBar.placeholder = "Search clubs, faults, drills"
        s.searchBar.autocapitalizationType = .none
        s.searchBar.delegate = self
        return s
    }()

    private lazy var collectionView: UICollectionView = {
        let layout = UICollectionViewCompositionalLayout { [weak self] _, env in
            guard let self else { return nil }
            var config = UICollectionLayoutListConfiguration(appearance: .insetGrouped)
            config.headerMode = .supplementary
            config.backgroundColor = .clear
            config.trailingSwipeActionsConfigurationProvider = { [weak self] indexPath in
                self?.trailingSwipe(at: indexPath)
            }
            config.leadingSwipeActionsConfigurationProvider = { [weak self] indexPath in
                self?.leadingSwipe(at: indexPath)
            }
            return NSCollectionLayoutSection.list(using: config, layoutEnvironment: env)
        }
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .clear
        cv.translatesAutoresizingMaskIntoConstraints = false
        cv.delegate = self
        cv.alwaysBounceVertical = true
        cv.allowsSelection = true
        cv.allowsMultipleSelectionDuringEditing = true
        cv.refreshControl = refreshControl
        return cv
    }()

    private var isMultiSelectMode = false {
        didSet {
            guard oldValue != isMultiSelectMode else { return }
            applyMultiSelectMode()
        }
    }
    private var multiSelectedIDs = Set<String>() {
        didSet { updateMultiSelectToolbar() }
    }

    private lazy var selectionToolbar = LibrarySelectionToolbar()
    private var selectionToolbarBottomConstraint: NSLayoutConstraint?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.background
        navigationItem.title = "Library"
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.searchController = searchController
        navigationItem.preferredSearchBarPlacement = .stacked
        navigationItem.hidesSearchBarWhenScrolling = true

        configureRegistrations()
        configureDataSource()
        layoutHierarchy()
        configureRightBarButtons()
        bind()
        viewModel.reload()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        viewModel.reload()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
    }

    private func configureRegistrations() {
        cellRegistration = UICollectionView.CellRegistration<LibrarySessionCell, Session> { [weak self] cell, _, session in
            cell.configure(with: session)
            cell.accessories = [.multiselect(displayed: .whenEditing)]
            cell.onWatchTap = { [weak self] in self?.presentVideo(for: session) }
        }
        sectionHeaderRegistration = UICollectionView.SupplementaryRegistration<UICollectionViewListCell>(
            elementKind: UICollectionView.elementKindSectionHeader
        ) { [weak self] headerView, _, indexPath in
            guard let self,
                  let section = self.dataSource.sectionIdentifier(for: indexPath.section) else { return }
            var content = UIListContentConfiguration.groupedHeader()
            content.text = section.title.uppercased()
            content.textProperties.font = .preferredFont(forTextStyle: .caption2).bolded()
            content.textProperties.color = DesignSystem.Colors.secondaryLabel
            headerView.contentConfiguration = content
        }
    }

    private func configureDataSource() {
        let cellReg = cellRegistration!
        let headerReg = sectionHeaderRegistration!
        dataSource = UICollectionViewDiffableDataSource<LibrarySection, Session>(
            collectionView: collectionView
        ) { cv, indexPath, session in
            cv.dequeueConfiguredReusableCell(using: cellReg, for: indexPath, item: session)
        }
        dataSource.supplementaryViewProvider = { cv, _, indexPath in
            cv.dequeueConfiguredReusableSupplementary(using: headerReg, for: indexPath)
        }
    }

    private func layoutHierarchy() {
        trendsHeader.translatesAutoresizingMaskIntoConstraints = false
        trendsContainer.translatesAutoresizingMaskIntoConstraints = false
        trendsContainer.addSubview(trendsHeader)
        NSLayoutConstraint.activate([
            trendsHeader.topAnchor.constraint(equalTo: trendsContainer.topAnchor, constant: 12),
            trendsHeader.bottomAnchor.constraint(equalTo: trendsContainer.bottomAnchor),
            trendsHeader.leadingAnchor.constraint(equalTo: trendsContainer.leadingAnchor, constant: 16),
            trendsHeader.trailingAnchor.constraint(equalTo: trendsContainer.trailingAnchor, constant: -16),
        ])

        topStack.axis = .vertical
        topStack.alignment = .fill
        topStack.spacing = 10
        topStack.translatesAutoresizingMaskIntoConstraints = false
        topStack.addArrangedSubview(trendsContainer)
        topStack.addArrangedSubview(filterBar)

        view.addSubview(topStack)
        view.addSubview(collectionView)
        view.addSubview(emptyView)
        view.addSubview(selectionToolbar)
        emptyView.translatesAutoresizingMaskIntoConstraints = false

        let safe = view.safeAreaLayoutGuide
        let hiddenBottom = selectionToolbar.bottomAnchor.constraint(
            equalTo: safe.bottomAnchor,
            constant: 100
        )
        selectionToolbarBottomConstraint = hiddenBottom

        NSLayoutConstraint.activate([
            topStack.topAnchor.constraint(equalTo: safe.topAnchor),
            topStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            collectionView.topAnchor.constraint(equalTo: topStack.bottomAnchor, constant: 6),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyView.topAnchor.constraint(equalTo: collectionView.topAnchor),
            emptyView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emptyView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emptyView.bottomAnchor.constraint(equalTo: safe.bottomAnchor),

            selectionToolbar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            selectionToolbar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            hiddenBottom,
        ])

        emptyView.alpha = 0
        emptyView.onPrimaryAction = { [weak self] in self?.handleEmptyAction() }
        filterBar.onSelect = { [weak self] kind in self?.handleFilterTap(kind: kind) }
        refreshControl.addAction(UIAction { [weak self] _ in self?.handleRefresh() }, for: .valueChanged)
        selectionToolbar.onShare = { [weak self] in self?.bulkShare() }
        selectionToolbar.onDelete = { [weak self] in self?.confirmBulkDelete() }
    }

    private func configureRightBarButtons() {
        let selectItem = UIBarButtonItem(
            title: "Select",
            primaryAction: UIAction { [weak self] _ in self?.beginMultiSelect() }
        )
        let sortItem = UIBarButtonItem(
            image: UIImage(systemName: "arrow.up.arrow.down"),
            menu: makeSortMenu()
        )
        navigationItem.rightBarButtonItems = [selectItem, sortItem]
    }

    private func makeSortMenu() -> UIMenu {
        let current = viewModel.sortPublisher.value
        let actions = LibraryViewModel.SortMode.allCases.map { mode in
            UIAction(
                title: mode.title,
                image: UIImage(systemName: mode.systemImage),
                state: mode == current ? .on : .off
            ) { [weak self] _ in
                self?.viewModel.setSort(mode)
                self?.configureRightBarButtons()
            }
        }
        return UIMenu(title: "Sort", children: actions)
    }

    private func bind() {
        viewModel.snapshotPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] snapshot in self?.applySnapshot(snapshot) }
            .store(in: &cancellables)

        viewModel.statsPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] stats in self?.applyStats(stats) }
            .store(in: &cancellables)

        viewModel.clubsPublisher.combineLatest(viewModel.filterPublisher)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] clubs, filter in
                self?.filterBar.configure(clubs: clubs, filter: filter)
            }
            .store(in: &cancellables)

        viewModel.errorPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in self?.presentError(message) }
            .store(in: &cancellables)
    }

    private func applySnapshot(_ snapshot: NSDiffableDataSourceSnapshot<LibrarySection, Session>) {
        dataSource.apply(snapshot, animatingDifferences: true)
        let totalItems = snapshot.numberOfItems
        let hasContent = totalItems > 0
        UIView.animate(withDuration: 0.22) {
            self.emptyView.alpha = hasContent ? 0 : 1
            self.collectionView.alpha = hasContent ? 1 : 0
        }
        if !hasContent {
            let state: LibraryEmptyStateView.State = viewModel.sessions.isEmpty ? .noSessions : .filtered
            emptyView.configure(state: state)
        }
        AppLogger.info("library snapshot: \(totalItems) sessions across \(snapshot.numberOfSections) sections", category: .library)
    }

    private func applyStats(_ stats: LibraryViewModel.Stats?) {
        let total = stats?.total ?? 0
        let showTrends = total >= 3 && !searchController.isActive && !isMultiSelectMode
        let showFilter = total > 0 && !isMultiSelectMode
        UIView.animate(withDuration: 0.2) {
            self.trendsContainer.isHidden = !showTrends
            self.trendsContainer.alpha = showTrends ? 1 : 0
            self.filterBar.isHidden = !showFilter
            self.filterBar.alpha = showFilter ? 1 : 0
        }
        if let stats {
            trendsHeader.configure(stats: stats)
        }
    }

    private func handleRefresh() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        viewModel.reload()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.refreshControl.endRefreshing()
        }
    }

    private func handleEmptyAction() {
        if !viewModel.filterPublisher.value.isEmpty || searchController.isActive {
            searchController.isActive = false
            viewModel.setFilter(LibraryViewModel.Filter())
        } else {
            tabBarController?.selectedIndex = 0
        }
    }

    private func handleFilterTap(kind: LibraryFilterBar.ChipKind) {
        var filter = viewModel.filterPublisher.value
        let currentKind = currentChipKind(for: filter)
        if kind == currentKind, kind != .all {
            filter.club = nil
            filter.favoritesOnly = false
        } else {
            switch kind {
            case .all:
                filter.club = nil
                filter.favoritesOnly = false
            case .favorites:
                filter.club = nil
                filter.favoritesOnly = true
            case .club(let name):
                filter.club = name
                filter.favoritesOnly = false
            }
        }
        viewModel.setFilter(filter)
    }

    private func currentChipKind(for filter: LibraryViewModel.Filter) -> LibraryFilterBar.ChipKind {
        if filter.favoritesOnly { return .favorites }
        if let club = filter.club { return .club(club) }
        return .all
    }

    private func trailingSwipe(at indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard !isMultiSelectMode, let session = dataSource.itemIdentifier(for: indexPath) else { return nil }
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, completion in
            self?.deleteSingle(session)
            completion(true)
        }
        delete.image = UIImage(systemName: "trash")
        return UISwipeActionsConfiguration(actions: [delete])
    }

    private func leadingSwipe(at indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard !isMultiSelectMode, let session = dataSource.itemIdentifier(for: indexPath) else { return nil }
        let favorite = UIContextualAction(
            style: .normal,
            title: session.isFavorite ? "Unfavorite" : "Favorite"
        ) { [weak self] _, _, completion in
            self?.toggleFavorite(session)
            completion(true)
        }
        favorite.image = UIImage(systemName: session.isFavorite ? "star.slash.fill" : "star.fill")
        favorite.backgroundColor = DesignSystem.Colors.warning
        return UISwipeActionsConfiguration(actions: [favorite])
    }

    private func toggleFavorite(_ session: Session) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        viewModel.toggleFavorite(sessionId: session.id)
    }

    private func deleteSingle(_ session: Session) {
        viewModel.delete(sessionIds: [session.id])
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func beginMultiSelect() {
        isMultiSelectMode = true
    }

    private func endMultiSelect() {
        isMultiSelectMode = false
        multiSelectedIDs.removeAll()
    }

    private func applyMultiSelectMode() {
        collectionView.isEditing = isMultiSelectMode
        if isMultiSelectMode {
            let done = UIBarButtonItem(
                title: "Done",
                primaryAction: UIAction { [weak self] _ in self?.endMultiSelect() }
            )
            let selectAll = UIBarButtonItem(
                title: "All",
                primaryAction: UIAction { [weak self] _ in self?.selectAll() }
            )
            navigationItem.rightBarButtonItems = [done, selectAll]
            navigationItem.searchController = nil
            showSelectionToolbar(true)
            updateMultiSelectToolbar()
        } else {
            collectionView.indexPathsForSelectedItems?.forEach {
                collectionView.deselectItem(at: $0, animated: false)
            }
            navigationItem.searchController = searchController
            configureRightBarButtons()
            showSelectionToolbar(false)
            navigationItem.title = "Library"
        }
    }

    private func showSelectionToolbar(_ shown: Bool) {
        view.layoutIfNeeded()
        selectionToolbarBottomConstraint?.constant = shown ? -12 : 100
        UIView.animate(
            withDuration: 0.28,
            delay: 0,
            usingSpringWithDamping: 0.85,
            initialSpringVelocity: 0.4,
            options: [.allowUserInteraction]
        ) {
            self.view.layoutIfNeeded()
            self.selectionToolbar.alpha = shown ? 1 : 0
        }
        let extraInset: CGFloat = shown ? 72 : 0
        var insets = collectionView.contentInset
        insets.bottom = extraInset
        collectionView.contentInset = insets
        collectionView.verticalScrollIndicatorInsets = UIEdgeInsets(top: 0, left: 0, bottom: extraInset, right: 0)
    }

    private func updateMultiSelectToolbar() {
        let n = multiSelectedIDs.count
        navigationItem.title = isMultiSelectMode
            ? (n == 0 ? "Select swings" : "\(n) selected")
            : "Library"
        selectionToolbar.configure(selectedCount: n)
    }

    private func selectAll() {
        let allIDs = Set(viewModel.visibleSessions.map(\.id))
        if multiSelectedIDs == allIDs {
            multiSelectedIDs.removeAll()
            collectionView.indexPathsForSelectedItems?.forEach {
                collectionView.deselectItem(at: $0, animated: true)
            }
        } else {
            multiSelectedIDs = allIDs
            for indexPath in allItemIndexPaths() {
                collectionView.selectItem(at: indexPath, animated: false, scrollPosition: [])
            }
        }
    }

    private func allItemIndexPaths() -> [IndexPath] {
        var paths: [IndexPath] = []
        let snapshot = dataSource.snapshot()
        for (sectionIndex, section) in snapshot.sectionIdentifiers.enumerated() {
            for (itemIndex, _) in snapshot.itemIdentifiers(inSection: section).enumerated() {
                paths.append(IndexPath(item: itemIndex, section: sectionIndex))
            }
        }
        return paths
    }

    private func confirmBulkDelete() {
        let n = multiSelectedIDs.count
        guard n > 0 else { return }
        let alert = UIAlertController(
            title: "Delete \(n) swing\(n == 1 ? "" : "s")?",
            message: "This removes them from your library and deletes their video files.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            guard let self else { return }
            self.viewModel.delete(sessionIds: Array(self.multiSelectedIDs))
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            self.endMultiSelect()
        })
        present(alert, animated: true)
    }

    private func bulkShare() {
        let selected = viewModel.sessions.filter { multiSelectedIDs.contains($0.id) }
        guard !selected.isEmpty else { return }
        let images = selected.map { ScorecardShareRenderer.image(for: $0) }
        let activity = UIActivityViewController(activityItems: images, applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = selectionToolbar
        activity.popoverPresentationController?.sourceRect = selectionToolbar.bounds
        present(activity, animated: true)
    }

    private func shareSingle(_ session: Session, sourceView: UIView?) {
        let image = ScorecardShareRenderer.image(for: session)
        var items: [Any] = [image]
        if let videoURL = session.videoFileURL() {
            items.append(videoURL)
        }
        let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let sourceView {
            activity.popoverPresentationController?.sourceView = sourceView
            activity.popoverPresentationController?.sourceRect = sourceView.bounds
        }
        present(activity, animated: true)
    }

    private func presentVideo(for session: Session) {
        let player = VideoPlayerViewController(session: session)
        present(player, animated: true)
    }

    private func presentError(_ message: String) {
        let alert = UIAlertController(title: "Something went wrong", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

extension LibraryViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard let session = dataSource.itemIdentifier(for: indexPath) else { return }
        if isMultiSelectMode {
            multiSelectedIDs.insert(session.id)
            return
        }
        collectionView.deselectItem(at: indexPath, animated: true)
        UISelectionFeedbackGenerator().selectionChanged()
        let scorecard = ScorecardViewController(analysis: session.analysis, createdAt: session.createdAt, context: .fromLibrary)
        navigationController?.pushViewController(scorecard, animated: true)
    }

    func collectionView(_ collectionView: UICollectionView, didDeselectItemAt indexPath: IndexPath) {
        guard isMultiSelectMode, let session = dataSource.itemIdentifier(for: indexPath) else { return }
        multiSelectedIDs.remove(session.id)
    }

    func collectionView(
        _ collectionView: UICollectionView,
        contextMenuConfigurationForItemsAt indexPaths: [IndexPath],
        point: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard !isMultiSelectMode,
              let indexPath = indexPaths.first,
              let session = dataSource.itemIdentifier(for: indexPath) else { return nil }
        let cell = collectionView.cellForItem(at: indexPath)
        return UIContextMenuConfiguration(identifier: session.id as NSString, previewProvider: nil) { [weak self] _ in
            self?.makeContextMenu(for: session, sourceView: cell)
        }
    }

    private func makeContextMenu(for session: Session, sourceView: UIView?) -> UIMenu {
        let watch = UIAction(
            title: "Watch swing",
            image: UIImage(systemName: "play.rectangle"),
            attributes: session.videoFileURL() == nil ? [.disabled] : []
        ) { [weak self] _ in
            self?.presentVideo(for: session)
        }
        let scorecard = UIAction(
            title: "Open scorecard",
            image: UIImage(systemName: "list.clipboard")
        ) { [weak self] _ in
            guard let self else { return }
            let vc = ScorecardViewController(analysis: session.analysis, createdAt: session.createdAt, context: .fromLibrary)
            self.navigationController?.pushViewController(vc, animated: true)
        }
        let favorite = UIAction(
            title: session.isFavorite ? "Unfavorite" : "Favorite",
            image: UIImage(systemName: session.isFavorite ? "star.slash" : "star")
        ) { [weak self] _ in
            self?.toggleFavorite(session)
        }
        let share = UIAction(
            title: "Share",
            image: UIImage(systemName: "square.and.arrow.up")
        ) { [weak self] _ in
            self?.shareSingle(session, sourceView: sourceView)
        }
        let delete = UIAction(
            title: "Delete",
            image: UIImage(systemName: "trash"),
            attributes: .destructive
        ) { [weak self] _ in
            self?.deleteSingle(session)
        }
        return UIMenu(children: [watch, scorecard, favorite, share, delete])
    }
}

extension LibraryViewController: UISearchResultsUpdating, UISearchBarDelegate, UISearchControllerDelegate {
    func updateSearchResults(for searchController: UISearchController) {
        let query = searchController.searchBar.text ?? ""
        viewModel.updateSearch(query)
        applyStats(viewModel.statsPublisher.value)
    }

    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        viewModel.updateSearch("")
        applyStats(viewModel.statsPublisher.value)
    }

    func willPresentSearchController(_ searchController: UISearchController) {
        applyStats(viewModel.statsPublisher.value)
    }

    func willDismissSearchController(_ searchController: UISearchController) {
        applyStats(viewModel.statsPublisher.value)
    }
}
