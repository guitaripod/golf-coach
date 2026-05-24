import AVFoundation
import AVKit
import Combine
import UIKit

@MainActor
final class VideoPlayerViewController: UIViewController {
    private let session: Session
    private let playerController = AVPlayerViewController()
    private var player: AVPlayer?
    private var loopObserver: NSObjectProtocol?
    private var loopCount = 0
    private let maxLoops = 3

    private lazy var infoCard: UIView = {
        let v = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
        v.translatesAutoresizingMaskIntoConstraints = false
        v.layer.cornerRadius = 14
        v.layer.cornerCurve = .continuous
        v.clipsToBounds = true
        return v
    }()
    private lazy var infoBadge = GradeBadgeView(size: 44)
    private lazy var clubLabel: UILabel = {
        let l = UILabel()
        l.font = DesignSystem.Typography.cardTitle
        l.textColor = .white
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()
    private lazy var dateLabel: UILabel = {
        let l = UILabel()
        l.font = .preferredFont(forTextStyle: .caption1)
        l.textColor = UIColor.white.withAlphaComponent(0.78)
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()
    private lazy var closeButton: UIButton = {
        var c = UIButton.Configuration.plain()
        c.image = UIImage(
            systemName: "xmark.circle.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 30, weight: .regular)
        )
        c.baseForegroundColor = UIColor.white.withAlphaComponent(0.9)
        let b = UIButton(configuration: c, primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        b.translatesAutoresizingMaskIntoConstraints = false
        b.accessibilityLabel = "Close"
        return b
    }()

    init(session: Session) {
        self.session = session
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
        modalTransitionStyle = .crossDissolve
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configurePlayer()
        layoutOverlay()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        player?.play()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        player?.pause()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if let observer = loopObserver {
            NotificationCenter.default.removeObserver(observer)
            loopObserver = nil
        }
        player?.replaceCurrentItem(with: nil)
    }

    private func configurePlayer() {
        guard let videoURL = session.videoFileURL() else {
            presentMissingFile()
            return
        }
        let player = AVPlayer(url: videoURL)
        player.actionAtItemEnd = .none
        self.player = player

        playerController.player = player
        playerController.showsPlaybackControls = true
        playerController.videoGravity = .resizeAspect
        playerController.allowsPictureInPicturePlayback = false
        playerController.view.backgroundColor = .black

        addChild(playerController)
        playerController.view.frame = view.bounds
        playerController.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(playerController.view)
        playerController.didMove(toParent: self)

        loopObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleLoop() }
        }
    }

    private func handleLoop() {
        loopCount += 1
        guard loopCount < maxLoops else {
            player?.seek(to: .zero)
            return
        }
        player?.seek(to: .zero)
        player?.play()
    }

    private func layoutOverlay() {
        view.addSubview(infoCard)
        view.addSubview(closeButton)
        infoBadge.translatesAutoresizingMaskIntoConstraints = false
        infoBadge.configure(grade: session.analysis.overallGrade)
        clubLabel.text = session.club.capitalized
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .full
        dateLabel.text = fmt.localizedString(for: session.createdAt, relativeTo: .now).capitalized

        let textStack = UIStackView(arrangedSubviews: [clubLabel, dateLabel])
        textStack.axis = .vertical
        textStack.alignment = .leading
        textStack.spacing = 2
        textStack.translatesAutoresizingMaskIntoConstraints = false

        let row = UIStackView(arrangedSubviews: [infoBadge, textStack])
        row.axis = .horizontal
        row.spacing = 10
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false

        guard let contentView = (infoCard as? UIVisualEffectView)?.contentView else { return }
        contentView.addSubview(row)

        NSLayoutConstraint.activate([
            infoCard.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            infoCard.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),

            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 10),
            row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),

            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            closeButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -10),
            closeButton.widthAnchor.constraint(equalToConstant: 44),
            closeButton.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    private func presentMissingFile() {
        let label = UILabel()
        label.text = "Video file is missing from this device.\nIt may have been removed."
        label.font = .preferredFont(forTextStyle: .body)
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 32),
            label.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -32),
        ])
    }
}
