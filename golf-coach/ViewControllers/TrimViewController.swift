import AVFoundation
import AVKit
import UIKit

@MainActor
final class TrimViewController: UIViewController {
    var onTrimConfirmed: ((URL, PoseMetrics, String) -> Void)?

    private static let clubChoices: [String] = [
        "Driver", "3 wood", "5 wood", "Hybrid",
        "3 iron", "4 iron", "5 iron", "6 iron", "7 iron", "8 iron", "9 iron",
        "PW", "GW", "SW", "LW", "Putter",
    ]
    private static let defaultWindowSeconds: Double = 2.0
    private static let minWindowSeconds: Double = 0.5
    private static let maxWindowSeconds: Double = 5.0
    private static let scrubTolerance = CMTime(seconds: 0.12, preferredTimescale: 600)

    private let sourceURL: URL
    private let asset: AVURLAsset
    private let pose: any PoseEstimating
    private let videoProcessor: any VideoProcessing
    private let impact = UIImpactFeedbackGenerator(style: .light)
    private var scrubGenerator: AVAssetImageGenerator { scrubGeneratorBox }

    private var selectedClub: String = "7 iron"
    private var assetDuration: Double = 0
    private var isProcessing = false
    private var isScrubbing = false
    private var userHasInteracted = false
    nonisolated(unsafe) private var loopBoundary: Any?
    nonisolated(unsafe) private var displayLink: CADisplayLink?
    nonisolated(unsafe) private let scrubGeneratorBox: AVAssetImageGenerator
    private let player: AVPlayer

    private lazy var playerLayer: AVPlayerLayer = {
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspect
        return layer
    }()
    private lazy var playerView: UIView = {
        let v = UIView()
        v.backgroundColor = .black
        v.layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        v.layer.cornerCurve = .continuous
        v.layer.masksToBounds = true
        v.layer.addSublayer(playerLayer)
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()
    private lazy var trimSlider: TrimSliderView = {
        let view = TrimSliderView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.onChange = { [weak self] change in
            self?.handleWindowChange(change)
        }
        return view
    }()
    private lazy var rangeLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .footnote).monospacedDigits()
        label.textColor = DesignSystem.Colors.secondaryLabel
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    private lazy var clubButton: UIButton = {
        var config = UIButton.Configuration.bordered()
        config.cornerStyle = .capsule
        config.image = UIImage(systemName: "figure.golf")
        config.imagePadding = 6
        config.imagePlacement = .leading
        config.baseForegroundColor = DesignSystem.Colors.label
        let trailingImage = UIImage(systemName: "chevron.up.chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold))
        let button = UIButton(configuration: config)
        button.setImage(trailingImage, for: .normal)
        button.semanticContentAttribute = .forceRightToLeft
        button.translatesAutoresizingMaskIntoConstraints = false
        button.showsMenuAsPrimaryAction = true
        button.changesSelectionAsPrimaryAction = false
        button.menu = makeClubMenu()
        return button
    }()
    private lazy var retakeButton: UIButton = {
        var config = UIButton.Configuration.plain()
        config.image = UIImage(
            systemName: "chevron.left",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        )
        config.title = "Retake"
        config.imagePadding = 4
        config.baseForegroundColor = DesignSystem.Colors.label
        config.background.backgroundColor = DesignSystem.Colors.surface
        config.background.cornerRadius = 18
        config.contentInsets = .init(top: 8, leading: 12, bottom: 8, trailing: 14)
        let btn = UIButton(configuration: config, primaryAction: UIAction { [weak self] _ in
            UISelectionFeedbackGenerator().selectionChanged()
            self?.navigationController?.popViewController(animated: true)
        })
        btn.translatesAutoresizingMaskIntoConstraints = false
        return btn
    }()
    private lazy var analyzeButton: UIButton = {
        var config = UIButton.Configuration.borderedProminent()
        config.title = "Analyze swing"
        config.image = UIImage(systemName: "wand.and.stars")
        config.imagePadding = 8
        config.cornerStyle = .large
        config.baseBackgroundColor = DesignSystem.Colors.accent
        let b = UIButton(configuration: config, primaryAction: UIAction { [weak self] _ in self?.confirm() })
        b.translatesAutoresizingMaskIntoConstraints = false
        return b
    }()
    private lazy var spinner: UIActivityIndicatorView = {
        let s = UIActivityIndicatorView(style: .medium)
        s.color = .white
        s.hidesWhenStopped = true
        s.translatesAutoresizingMaskIntoConstraints = false
        return s
    }()

    init(
        sourceURL: URL,
        pose: any PoseEstimating = PoseEstimator.shared,
        videoProcessor: any VideoProcessing = VideoProcessor.shared
    ) {
        self.sourceURL = sourceURL
        self.asset = AVURLAsset(url: sourceURL)
        self.pose = pose
        self.videoProcessor = videoProcessor
        self.player = AVPlayer(playerItem: AVPlayerItem(asset: asset))
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = Self.scrubTolerance
        generator.requestedTimeToleranceAfter = Self.scrubTolerance
        self.scrubGeneratorBox = generator
        super.init(nibName: nil, bundle: nil)
        player.isMuted = true
        player.automaticallyWaitsToMinimizeStalling = false
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.background
        title = "Trim swing"
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.hidesBackButton = true

        let safe = view.safeAreaLayoutGuide
        let hPad = DesignSystem.Layout.hPad

        view.addSubview(retakeButton)
        view.addSubview(clubButton)
        view.addSubview(playerView)
        view.addSubview(trimSlider)
        view.addSubview(rangeLabel)
        view.addSubview(analyzeButton)
        analyzeButton.addSubview(spinner)

        NSLayoutConstraint.activate([
            retakeButton.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),
            retakeButton.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 12),

            clubButton.centerYAnchor.constraint(equalTo: retakeButton.centerYAnchor),
            clubButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -12),
            clubButton.heightAnchor.constraint(equalToConstant: 36),

            analyzeButton.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: hPad),
            analyzeButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -hPad),
            analyzeButton.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -12),
            analyzeButton.heightAnchor.constraint(equalToConstant: 56),

            spinner.centerYAnchor.constraint(equalTo: analyzeButton.centerYAnchor),
            spinner.trailingAnchor.constraint(equalTo: analyzeButton.trailingAnchor, constant: -20),

            rangeLabel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: hPad),
            rangeLabel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -hPad),
            rangeLabel.bottomAnchor.constraint(equalTo: analyzeButton.topAnchor, constant: -12),

            trimSlider.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: hPad),
            trimSlider.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -hPad),
            trimSlider.bottomAnchor.constraint(equalTo: rangeLabel.topAnchor, constant: -8),
            trimSlider.heightAnchor.constraint(equalToConstant: 68),

            playerView.topAnchor.constraint(equalTo: retakeButton.bottomAnchor, constant: 12),
            playerView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            playerView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            playerView.bottomAnchor.constraint(equalTo: trimSlider.topAnchor, constant: -16),
        ])

        updateClubButton()
        installDisplayLink()
        Task { await loadAsset() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        playerLayer.frame = playerView.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        player.pause()
        displayLink?.invalidate()
        displayLink = nil
    }

    deinit {
        if let observer = loopBoundary { player.removeTimeObserver(observer) }
        displayLink?.invalidate()
        scrubGeneratorBox.cancelAllCGImageGeneration()
    }

    private var windowStartSec: Double {
        Double(trimSlider.windowStartFraction) * assetDuration
    }
    private var windowEndSec: Double {
        Double(trimSlider.windowEndFraction) * assetDuration
    }

    private func makeClubMenu() -> UIMenu {
        let actions = Self.clubChoices.map { name in
            UIAction(title: name, state: name == selectedClub ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.selectedClub = name
                self.updateClubButton()
                UISelectionFeedbackGenerator().selectionChanged()
            }
        }
        return UIMenu(title: "Club", children: actions)
    }

    private func updateClubButton() {
        var config = clubButton.configuration
        config?.title = selectedClub
        clubButton.configuration = config
        clubButton.menu = makeClubMenu()
    }

    private func installDisplayLink() {
        let link = CADisplayLink(target: self, selector: #selector(tickDisplayLink))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func tickDisplayLink() {
        guard assetDuration > 0, !isScrubbing else { return }
        let sec = player.currentTime().seconds
        trimSlider.setPlayhead(fraction: CGFloat(sec / assetDuration))
    }

    private func installLoopBoundary() {
        if let observer = loopBoundary {
            player.removeTimeObserver(observer)
            loopBoundary = nil
        }
        let endTime = CMTime(seconds: windowEndSec, preferredTimescale: 600)
        loopBoundary = player.addBoundaryTimeObserver(
            forTimes: [NSValue(time: endTime)],
            queue: .main
        ) { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                self.player.seek(
                    to: CMTime(seconds: self.windowStartSec, preferredTimescale: 600),
                    toleranceBefore: .zero,
                    toleranceAfter: .zero
                )
            }
        }
    }

    private func loadAsset() async {
        do {
            let duration = try await asset.load(.duration).seconds
            assetDuration = duration

            configureDefaultWindow(duration: duration)
            installLoopBoundary()
            seekPlayer(toSeconds: windowStartSec, accurate: true)
            player.play()

            Task { @MainActor [weak self] in
                guard let self else { return }
                let thumbCount = self.thumbnailCount(for: duration)
                if let thumbs = try? await self.videoProcessor.thumbnails(
                    for: self.asset,
                    count: thumbCount,
                    maxSize: CGSize(width: 72, height: 108)
                ) {
                    self.trimSlider.thumbnails = thumbs
                }
            }

            if duration > Self.defaultWindowSeconds {
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    guard let swing = try? await self.pose.sampleSwingWindow(in: self.asset, sampleCount: 12) else { return }
                    self.applyAutoSnap(swing: swing, duration: duration)
                }
            }
        } catch {
            AppLogger.error("trim load failed: \(error)", category: .capture)
        }
    }

    private func configureDefaultWindow(duration: Double) {
        let minWindowFraction = CGFloat(min(Self.minWindowSeconds, duration) / duration)
        let maxWindowFraction = CGFloat(min(Self.maxWindowSeconds, duration) / duration)
        let startFraction: CGFloat
        let endFraction: CGFloat
        if duration <= Self.defaultWindowSeconds {
            startFraction = 0
            endFraction = 1
        } else {
            let windowFraction = CGFloat(Self.defaultWindowSeconds / duration)
            let mid = duration / 2
            startFraction = CGFloat(max(0, mid - Self.defaultWindowSeconds / 2) / duration)
            endFraction = startFraction + windowFraction
        }
        trimSlider.configure(
            startFraction: startFraction,
            endFraction: endFraction,
            minWindowFraction: minWindowFraction,
            maxWindowFraction: maxWindowFraction
        )
        updateRangeLabel()
    }

    private func applyAutoSnap(swing: CMTimeRange, duration: Double) {
        guard !userHasInteracted, !isScrubbing, !isProcessing else { return }
        let center = swing.start.seconds + (swing.end.seconds - swing.start.seconds) / 2
        let proposed = max(0, min(center - Self.defaultWindowSeconds / 2, duration - Self.defaultWindowSeconds))
        let windowFraction = CGFloat(Self.defaultWindowSeconds / duration)
        let newStart = CGFloat(proposed / duration)
        let newEnd = newStart + windowFraction
        let currentStart = trimSlider.windowStartFraction
        guard abs(newStart - currentStart) > 0.01 else { return }
        let minWindowFraction = CGFloat(min(Self.minWindowSeconds, duration) / duration)
        let maxWindowFraction = CGFloat(min(Self.maxWindowSeconds, duration) / duration)
        UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.82, initialSpringVelocity: 0.3, options: [.allowUserInteraction]) {
            self.trimSlider.configure(
                startFraction: newStart,
                endFraction: newEnd,
                minWindowFraction: minWindowFraction,
                maxWindowFraction: maxWindowFraction
            )
            self.trimSlider.layoutIfNeeded()
        }
        updateRangeLabel()
        installLoopBoundary()
        seekPlayer(toSeconds: windowStartSec, accurate: true)
    }

    private func thumbnailCount(for duration: Double) -> Int {
        switch duration {
        case ..<3: return 20
        case ..<10: return 16
        default: return 12
        }
    }

    private func handleWindowChange(_ change: TrimSliderView.WindowChange) {
        userHasInteracted = true
        updateRangeLabel()
        let previewSec: Double = (change.source == .rightEdge) ? windowEndSec : windowStartSec
        if change.isCommit {
            isScrubbing = false
            installLoopBoundary()
            seekPlayer(toSeconds: windowStartSec, accurate: true)
            player.play()
        } else {
            if !isScrubbing {
                isScrubbing = true
                player.pause()
            }
            seekPlayer(toSeconds: previewSec, accurate: false)
        }
    }

    private func updateRangeLabel() {
        let startSec = windowStartSec
        let endSec = windowEndSec
        rangeLabel.text = String(
            format: "%.2fs → %.2fs   ·   %.2fs window",
            startSec, endSec, endSec - startSec
        )
    }

    private func seekPlayer(toSeconds seconds: Double, accurate: Bool) {
        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        if accurate {
            player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
        } else {
            player.seek(to: time, toleranceBefore: Self.scrubTolerance, toleranceAfter: Self.scrubTolerance)
        }
    }

    private func confirm() {
        guard !isProcessing else { return }
        isProcessing = true
        setAnalyzeButton(loading: true)
        impact.impactOccurred()
        player.pause()
        displayLink?.invalidate()
        displayLink = nil
        let start = max(0, windowStartSec)
        let end = min(assetDuration, windowEndSec)
        let cappedEnd = min(end, start + Self.maxWindowSeconds)
        let timeRange = CMTimeRange(
            start: CMTime(seconds: start, preferredTimescale: 600),
            end: CMTime(seconds: cappedEnd, preferredTimescale: 600)
        )

        Task { [club = selectedClub, asset = self.asset] in
            do {
                let trimmedURL = try await videoProcessor.exportTrimmedH264(asset: asset, timeRange: timeRange)
                let trimmedAsset = AVURLAsset(url: trimmedURL)
                let metrics = try await pose.estimateMetrics(for: trimmedAsset, sampledTimes: nil)
                AppLogger.info("metrics tempo=\(metrics.tempoMs)ms plane=\(metrics.planeDeg)° sway=\(metrics.headSwayCm)cm shoulder=\(metrics.shoulderTurnDeg)° hip=\(metrics.hipTurnDeg)°", category: .vision)
                self.onTrimConfirmed?(trimmedURL, metrics, club)
            } catch {
                AppLogger.error("trim confirm failed: \(error)", category: .capture)
                self.isProcessing = false
                self.setAnalyzeButton(loading: false)
                self.installDisplayLink()
                self.presentError(error)
            }
        }
    }

    private func setAnalyzeButton(loading: Bool) {
        analyzeButton.isEnabled = !loading
        if loading {
            spinner.startAnimating()
            var c = analyzeButton.configuration
            c?.title = "Preparing…"
            c?.image = nil
            analyzeButton.configuration = c
        } else {
            spinner.stopAnimating()
            var c = analyzeButton.configuration
            c?.title = "Analyze swing"
            c?.image = UIImage(systemName: "wand.and.stars")
            c?.imagePadding = 8
            analyzeButton.configuration = c
        }
    }

    private func presentError(_ error: any Error) {
        let alert = UIAlertController(title: "Couldn't prepare your swing", message: String(describing: error), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
