import AVFoundation
import UIKit

@MainActor
final class ScorecardVideoHeroView: UIView {
    var onTapToExpand: (() -> Void)?

    private let playerView = PlayerView()
    private let placeholderIcon = UIImageView()
    private let gradientOverlay = GradientView()
    private let topGradient = GradientView()
    private let clubLabel = UILabel()
    private let dateLabel = UILabel()
    private let gradeBadge = GradeBadgeView(size: 56)
    private let muteIndicator = UIImageView()
    private let expandIcon = UIImageView()

    private var player: AVPlayer?
    private var loopObserver: NSObjectProtocol?
    private var aspectConstraint: NSLayoutConstraint?
    private var sessionId: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false

        playerView.translatesAutoresizingMaskIntoConstraints = false
        playerView.backgroundColor = UIColor(white: 0.06, alpha: 1)
        playerView.clipsToBounds = true
        playerView.layer.cornerRadius = 18
        playerView.layer.cornerCurve = .continuous
        playerView.playerLayer.videoGravity = .resizeAspectFill
        addSubview(playerView)

        placeholderIcon.translatesAutoresizingMaskIntoConstraints = false
        placeholderIcon.image = UIImage(
            systemName: "figure.golf",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 72, weight: .regular)
        )
        placeholderIcon.tintColor = UIColor.white.withAlphaComponent(0.18)
        placeholderIcon.contentMode = .center

        topGradient.translatesAutoresizingMaskIntoConstraints = false
        topGradient.colors = [
            UIColor.black.withAlphaComponent(0.42).cgColor,
            UIColor.black.withAlphaComponent(0).cgColor,
        ]
        topGradient.startPoint = CGPoint(x: 0.5, y: 0)
        topGradient.endPoint = CGPoint(x: 0.5, y: 1)
        topGradient.isUserInteractionEnabled = false

        gradientOverlay.translatesAutoresizingMaskIntoConstraints = false
        gradientOverlay.colors = [
            UIColor.black.withAlphaComponent(0).cgColor,
            UIColor.black.withAlphaComponent(0.7).cgColor,
        ]
        gradientOverlay.startPoint = CGPoint(x: 0.5, y: 0.2)
        gradientOverlay.endPoint = CGPoint(x: 0.5, y: 1)
        gradientOverlay.isUserInteractionEnabled = false

        clubLabel.font = DesignSystem.Typography.title
        clubLabel.textColor = .white
        clubLabel.adjustsFontSizeToFitWidth = true
        clubLabel.minimumScaleFactor = 0.6
        clubLabel.numberOfLines = 1
        clubLabel.translatesAutoresizingMaskIntoConstraints = false
        clubLabel.layer.shadowColor = UIColor.black.cgColor
        clubLabel.layer.shadowOpacity = 0.4
        clubLabel.layer.shadowRadius = 4
        clubLabel.layer.shadowOffset = CGSize(width: 0, height: 2)

        dateLabel.font = .preferredFont(forTextStyle: .footnote).bolded()
        dateLabel.textColor = UIColor.white.withAlphaComponent(0.82)
        dateLabel.translatesAutoresizingMaskIntoConstraints = false

        gradeBadge.translatesAutoresizingMaskIntoConstraints = false
        gradeBadge.layer.shadowColor = UIColor.black.cgColor
        gradeBadge.layer.shadowOpacity = 0.4
        gradeBadge.layer.shadowRadius = 8
        gradeBadge.layer.shadowOffset = CGSize(width: 0, height: 4)

        muteIndicator.translatesAutoresizingMaskIntoConstraints = false
        muteIndicator.image = UIImage(
            systemName: "speaker.slash.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
        )
        muteIndicator.tintColor = UIColor.white.withAlphaComponent(0.7)
        muteIndicator.isHidden = true

        expandIcon.translatesAutoresizingMaskIntoConstraints = false
        expandIcon.image = UIImage(
            systemName: "arrow.up.left.and.arrow.down.right",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        )
        expandIcon.tintColor = .white
        expandIcon.alpha = 0.7
        expandIcon.layer.shadowColor = UIColor.black.cgColor
        expandIcon.layer.shadowOpacity = 0.4
        expandIcon.layer.shadowRadius = 3
        expandIcon.layer.shadowOffset = .zero

        playerView.addSubview(placeholderIcon)
        playerView.addSubview(topGradient)
        playerView.addSubview(gradientOverlay)
        playerView.addSubview(clubLabel)
        playerView.addSubview(dateLabel)
        playerView.addSubview(gradeBadge)
        playerView.addSubview(muteIndicator)
        playerView.addSubview(expandIcon)

        let aspect = playerView.heightAnchor.constraint(
            equalTo: playerView.widthAnchor,
            multiplier: 0.75
        )
        aspect.priority = .defaultHigh
        aspect.isActive = true
        aspectConstraint = aspect

        NSLayoutConstraint.activate([
            playerView.topAnchor.constraint(equalTo: topAnchor),
            playerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            playerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            playerView.bottomAnchor.constraint(equalTo: bottomAnchor),

            placeholderIcon.centerXAnchor.constraint(equalTo: playerView.centerXAnchor),
            placeholderIcon.centerYAnchor.constraint(equalTo: playerView.centerYAnchor),

            topGradient.topAnchor.constraint(equalTo: playerView.topAnchor),
            topGradient.leadingAnchor.constraint(equalTo: playerView.leadingAnchor),
            topGradient.trailingAnchor.constraint(equalTo: playerView.trailingAnchor),
            topGradient.heightAnchor.constraint(equalToConstant: 70),

            gradientOverlay.leadingAnchor.constraint(equalTo: playerView.leadingAnchor),
            gradientOverlay.trailingAnchor.constraint(equalTo: playerView.trailingAnchor),
            gradientOverlay.bottomAnchor.constraint(equalTo: playerView.bottomAnchor),
            gradientOverlay.heightAnchor.constraint(equalToConstant: 130),

            clubLabel.leadingAnchor.constraint(equalTo: playerView.leadingAnchor, constant: 20),
            clubLabel.trailingAnchor.constraint(lessThanOrEqualTo: gradeBadge.leadingAnchor, constant: -12),
            clubLabel.bottomAnchor.constraint(equalTo: dateLabel.topAnchor, constant: -2),

            dateLabel.leadingAnchor.constraint(equalTo: playerView.leadingAnchor, constant: 20),
            dateLabel.bottomAnchor.constraint(equalTo: playerView.bottomAnchor, constant: -18),

            gradeBadge.trailingAnchor.constraint(equalTo: playerView.trailingAnchor, constant: -16),
            gradeBadge.bottomAnchor.constraint(equalTo: playerView.bottomAnchor, constant: -16),

            muteIndicator.topAnchor.constraint(equalTo: playerView.topAnchor, constant: 14),
            muteIndicator.trailingAnchor.constraint(equalTo: playerView.trailingAnchor, constant: -14),

            expandIcon.topAnchor.constraint(equalTo: playerView.topAnchor, constant: 14),
            expandIcon.leadingAnchor.constraint(equalTo: playerView.leadingAnchor, constant: 14),
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        playerView.addGestureRecognizer(tap)
        playerView.isUserInteractionEnabled = true
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    @objc private func handleTap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        onTapToExpand?()
    }

    func configure(session: Session) {
        sessionId = session.id
        clubLabel.text = session.club.capitalized
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .full
        dateLabel.text = fmt.localizedString(for: session.createdAt, relativeTo: .now).capitalized
        gradeBadge.configure(grade: session.analysis.overallGrade)

        if let cached = ThumbnailCache.shared.cached(sessionId: session.id) {
            updateAspectRatio(from: cached)
        } else {
            Task { [weak self] in
                let image = await ThumbnailCache.shared.thumbnail(for: session)
                guard let self, self.sessionId == session.id else { return }
                self.updateAspectRatio(from: image)
            }
        }

        configurePlayer(videoURL: session.videoFileURL())
    }

    private func updateAspectRatio(from image: UIImage?) {
        let ratio: CGFloat
        if let image, image.size.width > 0 {
            ratio = min(max(image.size.height / image.size.width, 0.56), 1.5)
        } else {
            ratio = 0.75
        }
        guard let current = aspectConstraint, abs(current.multiplier - ratio) > 0.005 else { return }
        current.isActive = false
        let new = playerView.heightAnchor.constraint(
            equalTo: playerView.widthAnchor,
            multiplier: ratio
        )
        new.priority = .defaultHigh
        new.isActive = true
        aspectConstraint = new
        setNeedsLayout()
    }

    private func configurePlayer(videoURL: URL?) {
        cleanupObserver()
        if let url = videoURL {
            placeholderIcon.isHidden = true
            let item = AVPlayerItem(url: url)
            let player = AVPlayer(playerItem: item)
            player.actionAtItemEnd = .none
            player.isMuted = true
            self.player = player
            playerView.player = player
            loopObserver = NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: item,
                queue: .main
            ) { [weak player] _ in
                Task { @MainActor in
                    player?.seek(to: .zero)
                    player?.play()
                }
            }
        } else {
            placeholderIcon.isHidden = false
            playerView.player = nil
            player = nil
        }
    }

    func play() {
        player?.play()
    }

    func pause() {
        player?.pause()
    }

    func cleanup() {
        cleanupObserver()
        player?.pause()
        playerView.player = nil
        player = nil
    }

    private func cleanupObserver() {
        if let observer = loopObserver {
            NotificationCenter.default.removeObserver(observer)
            loopObserver = nil
        }
    }
}

@MainActor
final class PlayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    var player: AVPlayer? {
        get { playerLayer.player }
        set { playerLayer.player = newValue }
    }
}
