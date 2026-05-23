import Combine
import UIKit

@MainActor
final class MeViewController: UIViewController {
    var onSignOut: (() -> Void)?
    private let auth: any AuthProviding
    private let database = DatabaseManager.shared
    private var sessions: [Session] = []

    private lazy var scrollView: UIScrollView = {
        let v = UIScrollView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.alwaysBounceVertical = true
        return v
    }()
    private lazy var contentStack: UIStackView = {
        let s = UIStackView()
        s.axis = .vertical
        s.spacing = 22
        s.translatesAutoresizingMaskIntoConstraints = false
        return s
    }()

    private lazy var avatarView: UIView = {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.backgroundColor = DesignSystem.Colors.accent.withAlphaComponent(0.16)
        v.layer.cornerRadius = 36
        v.layer.cornerCurve = .continuous
        return v
    }()
    private lazy var avatarLabel: UILabel = {
        let l = UILabel()
        l.font = DesignSystem.Typography.gradeGlyph(28)
        l.textColor = DesignSystem.Colors.accent
        l.textAlignment = .center
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()
    private lazy var nameLabel: UILabel = {
        let l = UILabel()
        l.font = DesignSystem.Typography.sectionTitle
        l.textColor = DesignSystem.Colors.label
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()
    private lazy var emailLabel: UILabel = {
        let l = UILabel()
        l.font = .preferredFont(forTextStyle: .footnote)
        l.textColor = DesignSystem.Colors.secondaryLabel
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()

    private lazy var totalTile = StatTileView(caption: "Total swings")
    private lazy var bestTile = StatTileView(caption: "Best grade", accent: DesignSystem.Colors.success)
    private lazy var avgTile = StatTileView(caption: "Average")
    private lazy var streakTile = StatTileView(caption: "Streak")

    private lazy var recentList: UIStackView = {
        let s = UIStackView()
        s.axis = .vertical
        s.spacing = 6
        s.translatesAutoresizingMaskIntoConstraints = false
        return s
    }()

    private lazy var recentHeader: UILabel = {
        let l = UILabel()
        l.text = "RECENT"
        l.font = .preferredFont(forTextStyle: .caption2).bolded()
        l.textColor = DesignSystem.Colors.tertiaryLabel
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()
    private lazy var recentCard: UIView = {
        let v = UIView()
        v.backgroundColor = DesignSystem.Colors.surface
        v.layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        v.layer.cornerCurve = .continuous
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()

    private lazy var exportButton: UIButton = {
        var c = UIButton.Configuration.bordered()
        c.title = "Export logs"
        c.image = UIImage(systemName: "doc.text")
        c.imagePadding = 8
        c.cornerStyle = .large
        let b = UIButton(configuration: c, primaryAction: UIAction { [weak self] _ in self?.shareLogs() })
        b.translatesAutoresizingMaskIntoConstraints = false
        b.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return b
    }()
    private lazy var signOutButton: UIButton = {
        var c = UIButton.Configuration.bordered()
        c.title = "Sign out"
        c.image = UIImage(systemName: "rectangle.portrait.and.arrow.right")
        c.imagePadding = 8
        c.cornerStyle = .large
        c.baseForegroundColor = DesignSystem.Colors.danger
        let b = UIButton(configuration: c, primaryAction: UIAction { [weak self] _ in self?.handleSignOut() })
        b.translatesAutoresizingMaskIntoConstraints = false
        b.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return b
    }()
    private lazy var footnoteLabel: UILabel = {
        let l = UILabel()
        l.text = "Logs at Library/Logs/golf-coach.log inside the sandbox."
        l.font = .preferredFont(forTextStyle: .caption2)
        l.textColor = DesignSystem.Colors.tertiaryLabel
        l.numberOfLines = 0
        l.textAlignment = .center
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()

    init(auth: any AuthProviding = AuthService.shared) {
        self.auth = auth
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.background
        navigationItem.largeTitleDisplayMode = .never
        layoutHierarchy()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadProfile()
        Task { [weak self] in
            await AuthService.shared.refreshMe()
            await MainActor.run { self?.reloadProfile() }
        }
    }

    private func layoutHierarchy() {
        view.addSubview(scrollView)
        scrollView.addSubview(contentStack)

        let header = makeHeader()
        let statsGrid = makeStatsGrid()
        let recentSection = makeRecentSection()
        let actionsStack = UIStackView(arrangedSubviews: [exportButton, signOutButton])
        actionsStack.axis = .vertical
        actionsStack.spacing = 10
        actionsStack.translatesAutoresizingMaskIntoConstraints = false

        contentStack.addArrangedSubview(header)
        contentStack.addArrangedSubview(statsGrid)
        contentStack.addArrangedSubview(recentSection)
        contentStack.addArrangedSubview(actionsStack)
        contentStack.addArrangedSubview(footnoteLabel)

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safe.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 24),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40),
        ])
    }

    private func makeHeader() -> UIView {
        avatarView.addSubview(avatarLabel)
        NSLayoutConstraint.activate([
            avatarView.widthAnchor.constraint(equalToConstant: 72),
            avatarView.heightAnchor.constraint(equalToConstant: 72),
            avatarLabel.centerXAnchor.constraint(equalTo: avatarView.centerXAnchor),
            avatarLabel.centerYAnchor.constraint(equalTo: avatarView.centerYAnchor),
        ])
        let textStack = UIStackView(arrangedSubviews: [nameLabel, emailLabel])
        textStack.axis = .vertical
        textStack.spacing = 4
        textStack.alignment = .leading
        textStack.translatesAutoresizingMaskIntoConstraints = false
        let header = UIStackView(arrangedSubviews: [avatarView, textStack])
        header.axis = .horizontal
        header.spacing = 16
        header.alignment = .center
        header.translatesAutoresizingMaskIntoConstraints = false
        return header
    }

    private func makeStatsGrid() -> UIView {
        let row1 = UIStackView(arrangedSubviews: [totalTile, bestTile])
        row1.axis = .horizontal
        row1.spacing = 12
        row1.distribution = .fillEqually
        row1.translatesAutoresizingMaskIntoConstraints = false

        let row2 = UIStackView(arrangedSubviews: [avgTile, streakTile])
        row2.axis = .horizontal
        row2.spacing = 12
        row2.distribution = .fillEqually
        row2.translatesAutoresizingMaskIntoConstraints = false

        let grid = UIStackView(arrangedSubviews: [row1, row2])
        grid.axis = .vertical
        grid.spacing = 12
        grid.translatesAutoresizingMaskIntoConstraints = false
        return grid
    }

    private func makeRecentSection() -> UIView {
        recentCard.addSubview(recentList)
        NSLayoutConstraint.activate([
            recentList.topAnchor.constraint(equalTo: recentCard.topAnchor, constant: 4),
            recentList.leadingAnchor.constraint(equalTo: recentCard.leadingAnchor, constant: 0),
            recentList.trailingAnchor.constraint(equalTo: recentCard.trailingAnchor, constant: 0),
            recentList.bottomAnchor.constraint(equalTo: recentCard.bottomAnchor, constant: -4),
        ])
        let section = UIStackView(arrangedSubviews: [recentHeader, recentCard])
        section.axis = .vertical
        section.spacing = 8
        section.translatesAutoresizingMaskIntoConstraints = false
        return section
    }

    private func reloadProfile() {
        let user = auth.currentUser
        let displayName = user?.name?.trimmingCharacters(in: .whitespaces).nilIfEmpty
            ?? user?.email?.components(separatedBy: "@").first
            ?? "Golfer"
        nameLabel.text = displayName
        emailLabel.text = user?.email ?? "Signed in with Apple"
        avatarLabel.text = String(displayName.prefix(1)).uppercased()

        sessions = []
        if let userId = user?.id {
            do {
                let records = try database.fetchSessions(userId: userId)
                sessions = records.compactMap { try? $0.toSession() }
            } catch {
                AppLogger.error("me stats fetch failed: \(error)", category: .library)
            }
        }
        updateStats()
        updateRecentList()
    }

    private func updateStats() {
        totalTile.configure(value: "\(sessions.count)", footnote: sessions.isEmpty ? "Record one to start" : "swings analyzed")

        if let best = sessions.map(\.analysis.overallGrade).min() {
            bestTile.configure(value: best.rawValue, footnote: "Best so far", accent: best.tier.tint)
        } else {
            bestTile.configure(value: "—", footnote: "No swings yet")
        }

        if !sessions.isEmpty {
            let avgOrder = Double(sessions.map(\.analysis.overallGrade.sortOrder).reduce(0, +)) / Double(sessions.count)
            let avg = Grade.allCases.min { abs(Double($0.sortOrder) - avgOrder) < abs(Double($1.sortOrder) - avgOrder) } ?? .b
            avgTile.configure(value: avg.rawValue, footnote: "Across \(sessions.count) swings", accent: avg.tier.tint)
        } else {
            avgTile.configure(value: "—", footnote: "—")
        }

        streakTile.configure(value: "\(currentStreak())d", footnote: "Consecutive practice days")
    }

    private func currentStreak() -> Int {
        guard !sessions.isEmpty else { return 0 }
        let calendar = Calendar.current
        let uniqueDays = Set(sessions.map { calendar.startOfDay(for: $0.createdAt) })
        var day = calendar.startOfDay(for: Date())
        var streak = 0
        while uniqueDays.contains(day) {
            streak += 1
            guard let prior = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = prior
        }
        return streak
    }

    private func updateRecentList() {
        recentList.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let recent = Array(sessions.prefix(5))
        if recent.isEmpty {
            let empty = UILabel()
            empty.text = "No swings yet. Record your first one in the Record tab."
            empty.font = .preferredFont(forTextStyle: .footnote)
            empty.textColor = DesignSystem.Colors.secondaryLabel
            empty.numberOfLines = 0
            empty.textAlignment = .center
            empty.translatesAutoresizingMaskIntoConstraints = false
            let wrap = UIView()
            wrap.addSubview(empty)
            NSLayoutConstraint.activate([
                empty.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 16),
                empty.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
                empty.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
                empty.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -16),
            ])
            recentList.addArrangedSubview(wrap)
            return
        }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        for (idx, session) in recent.enumerated() {
            let row = makeRecentRow(session: session, dateText: formatter.string(from: session.createdAt))
            recentList.addArrangedSubview(row)
            if idx < recent.count - 1 {
                let divider = UIView()
                divider.backgroundColor = DesignSystem.Colors.separator
                divider.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
                let wrap = UIView()
                wrap.addSubview(divider)
                divider.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    divider.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
                    divider.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
                    divider.topAnchor.constraint(equalTo: wrap.topAnchor),
                    divider.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
                ])
                recentList.addArrangedSubview(wrap)
            }
        }
    }

    private func makeRecentRow(session: Session, dateText: String) -> UIView {
        let row = UIControl()
        row.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: "figure.golf"))
        icon.tintColor = session.analysis.overallGrade.tier.tint
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        icon.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = session.club.capitalized
        titleLabel.font = DesignSystem.Typography.cardTitle
        titleLabel.textColor = DesignSystem.Colors.label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let subtitleLabel = UILabel()
        subtitleLabel.text = dateText
        subtitleLabel.font = .preferredFont(forTextStyle: .caption1)
        subtitleLabel.textColor = DesignSystem.Colors.secondaryLabel
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let gradeLabel = UILabel()
        gradeLabel.text = session.analysis.overallGrade.rawValue
        gradeLabel.font = DesignSystem.Typography.gradeGlyph(22)
        gradeLabel.textColor = session.analysis.overallGrade.tier.tint
        gradeLabel.translatesAutoresizingMaskIntoConstraints = false

        let textStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(icon)
        row.addSubview(textStack)
        row.addSubview(gradeLabel)
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            textStack.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 12),
            textStack.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            textStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
            textStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: gradeLabel.leadingAnchor, constant: -10),

            gradeLabel.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
            gradeLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])
        return row
    }

    private func handleSignOut() {
        let alert = UIAlertController(
            title: "Sign out?",
            message: "Your local swings will be erased. Sign back in to start fresh.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Sign out", style: .destructive) { [weak self] _ in
            guard let self else { return }
            do {
                try self.auth.signOut()
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                self.onSignOut?()
            } catch {
                AppLogger.error("sign out failed: \(error)", category: .auth)
            }
        })
        present(alert, animated: true)
    }

    private func shareLogs() {
        let url = AppLogger.currentLogFileURL
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = exportButton
        present(sheet, animated: true)
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
