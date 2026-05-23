import Combine
import UIKit

@MainActor
final class LibraryViewController: UIViewController {
    private let viewModel = LibraryViewModel()
    private var dataSource: UICollectionViewDiffableDataSource<Int, Session>!
    private var cancellables = Set<AnyCancellable>()

    private lazy var collectionView: UICollectionView = {
        var config = UICollectionLayoutListConfiguration(appearance: .insetGrouped)
        config.backgroundColor = .clear
        config.trailingSwipeActionsConfigurationProvider = { [weak self] indexPath in
            self?.swipeActions(at: indexPath)
        }
        let layout = UICollectionViewCompositionalLayout.list(using: config)
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .clear
        cv.translatesAutoresizingMaskIntoConstraints = false
        cv.delegate = self
        cv.allowsSelection = true
        cv.allowsMultipleSelection = false
        return cv
    }()
    private lazy var emptyView: UIView = {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: "tray"))
        icon.tintColor = DesignSystem.Colors.tertiaryLabel
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 56, weight: .light)
        icon.translatesAutoresizingMaskIntoConstraints = false

        let title = UILabel()
        title.text = "No swings yet"
        title.font = DesignSystem.Typography.sectionTitle
        title.textColor = DesignSystem.Colors.label
        title.textAlignment = .center
        title.translatesAutoresizingMaskIntoConstraints = false

        let subtitle = UILabel()
        subtitle.text = "Record or upload a swing in the Record tab — it'll show up here."
        subtitle.font = .preferredFont(forTextStyle: .footnote)
        subtitle.textColor = DesignSystem.Colors.secondaryLabel
        subtitle.numberOfLines = 0
        subtitle.textAlignment = .center
        subtitle.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [icon, title, subtitle])
        stack.axis = .vertical
        stack.spacing = 12
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        v.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: v.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: v.centerYAnchor, constant: -32),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: v.leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: v.trailingAnchor, constant: -32),
        ])
        return v
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.background
        navigationItem.largeTitleDisplayMode = .never

        view.addSubview(emptyView)
        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            emptyView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emptyView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emptyView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])

        configureDataSource()
        bind()
        viewModel.reload()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        viewModel.reload()
    }

    private func bind() {
        viewModel.snapshotPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] snapshot in
                guard let self else { return }
                self.dataSource.apply(snapshot, animatingDifferences: true)
                let isEmpty = snapshot.numberOfItems == 0
                UIView.animate(withDuration: 0.25) {
                    self.emptyView.alpha = isEmpty ? 1 : 0
                    self.collectionView.alpha = isEmpty ? 0 : 1
                }
                AppLogger.info("library snapshot: \(snapshot.numberOfItems) sessions", category: .library)
            }
            .store(in: &cancellables)
    }

    private func configureDataSource() {
        let registration = UICollectionView.CellRegistration<LibrarySessionCell, Session> { cell, _, session in
            cell.configure(with: session)
        }
        dataSource = UICollectionViewDiffableDataSource<Int, Session>(collectionView: collectionView) { cv, indexPath, session in
            cv.dequeueConfiguredReusableCell(using: registration, for: indexPath, item: session)
        }
    }

    private func swipeActions(at indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard let session = dataSource.itemIdentifier(for: indexPath) else { return nil }
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, completion in
            self?.deleteSession(session)
            completion(true)
        }
        delete.image = UIImage(systemName: "trash")
        return UISwipeActionsConfiguration(actions: [delete])
    }

    private func deleteSession(_ session: Session) {
        do {
            try DatabaseManager.shared.deleteSession(id: session.id)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            viewModel.reload()
        } catch {
            AppLogger.error("delete session failed: \(error)", category: .library)
        }
    }
}

extension LibraryViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        guard let session = dataSource.itemIdentifier(for: indexPath) else {
            AppLogger.warning("library tap with no session at \(indexPath)", category: .library)
            return
        }
        AppLogger.info("library tap → scorecard \(session.id) (\(session.club))", category: .library)
        UISelectionFeedbackGenerator().selectionChanged()
        let scorecard = ScorecardViewController(analysis: session.analysis, createdAt: session.createdAt, context: .fromLibrary)
        navigationController?.pushViewController(scorecard, animated: true)
    }
}
