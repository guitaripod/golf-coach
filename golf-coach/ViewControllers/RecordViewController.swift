import AVFoundation
import Combine
import PhotosUI
import UIKit

@MainActor
final class RecordViewController: UIViewController {
    private let camera: any CameraCapturing
    private var cancellables = Set<AnyCancellable>()
    private let impact = UIImpactFeedbackGenerator(style: .light)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)

    private enum PreviewState { case loading, denied, live }
    private var previewState: PreviewState = .loading {
        didSet { applyPreviewState() }
    }
    private var isRecording = false

    private static let maxRecordingSeconds: TimeInterval = 5.0
    private var recordingStartedAt: Date?
    private var recordingTickTimer: Timer?

    private lazy var cameraView: UIView = {
        let v = UIView()
        v.backgroundColor = .black
        v.translatesAutoresizingMaskIntoConstraints = false
        v.layer.addSublayer(camera.previewLayer)
        return v
    }()

    private lazy var bottomVignette: GradientView = {
        let g = GradientView()
        g.translatesAutoresizingMaskIntoConstraints = false
        g.colors = [
            UIColor.black.withAlphaComponent(0).cgColor,
            UIColor.black.withAlphaComponent(0.55).cgColor,
        ]
        g.startPoint = CGPoint(x: 0.5, y: 0)
        g.endPoint = CGPoint(x: 0.5, y: 1)
        g.isUserInteractionEnabled = false
        return g
    }()

    private lazy var topVignette: GradientView = {
        let g = GradientView()
        g.translatesAutoresizingMaskIntoConstraints = false
        g.colors = [
            UIColor.black.withAlphaComponent(0.35).cgColor,
            UIColor.black.withAlphaComponent(0).cgColor,
        ]
        g.startPoint = CGPoint(x: 0.5, y: 0)
        g.endPoint = CGPoint(x: 0.5, y: 1)
        g.isUserInteractionEnabled = false
        return g
    }()

    private lazy var emptyStateView: UIView = {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.backgroundColor = DesignSystem.Colors.background
        return v
    }()
    private lazy var emptyIcon: UIImageView = {
        let iv = UIImageView(image: UIImage(systemName: "figure.golf"))
        iv.contentMode = .scaleAspectFit
        iv.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 72, weight: .light)
        iv.tintColor = DesignSystem.Colors.tertiaryLabel
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()
    private lazy var emptyTitle: UILabel = {
        let l = UILabel()
        l.font = DesignSystem.Typography.sectionTitle
        l.textColor = DesignSystem.Colors.label
        l.text = "Capture your swing"
        l.textAlignment = .center
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()
    private lazy var emptySubtitle: UILabel = {
        let l = UILabel()
        l.font = .preferredFont(forTextStyle: .footnote)
        l.textColor = DesignSystem.Colors.secondaryLabel
        l.numberOfLines = 0
        l.textAlignment = .center
        l.text = "Allow camera access to record. You can also import a clip from your library."
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()
    private lazy var settingsButton: UIButton = {
        var c = UIButton.Configuration.bordered()
        c.title = "Open Settings"
        c.image = UIImage(systemName: "gear")
        c.imagePadding = 6
        c.cornerStyle = .capsule
        let b = UIButton(configuration: c, primaryAction: UIAction { [weak self] _ in self?.openSettings() })
        b.translatesAutoresizingMaskIntoConstraints = false
        b.isHidden = true
        return b
    }()

    private let recordingDot = UIView()
    private let recordingTimerLabel = UILabel()
    private lazy var recordingPill: UIView = {
        let v = UIView()
        v.backgroundColor = UIColor.black.withAlphaComponent(0.62)
        v.layer.cornerRadius = 14
        v.translatesAutoresizingMaskIntoConstraints = false
        v.isHidden = true

        recordingDot.backgroundColor = DesignSystem.Colors.danger
        recordingDot.layer.cornerRadius = 5
        recordingDot.translatesAutoresizingMaskIntoConstraints = false

        recordingTimerLabel.text = "0.0s"
        recordingTimerLabel.textColor = .white
        recordingTimerLabel.font = .preferredFont(forTextStyle: .footnote).monospacedDigits().bolded()
        recordingTimerLabel.translatesAutoresizingMaskIntoConstraints = false

        v.addSubview(recordingDot)
        v.addSubview(recordingTimerLabel)
        NSLayoutConstraint.activate([
            recordingDot.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 12),
            recordingDot.centerYAnchor.constraint(equalTo: v.centerYAnchor),
            recordingDot.widthAnchor.constraint(equalToConstant: 10),
            recordingDot.heightAnchor.constraint(equalToConstant: 10),
            recordingTimerLabel.leadingAnchor.constraint(equalTo: recordingDot.trailingAnchor, constant: 8),
            recordingTimerLabel.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -12),
            recordingTimerLabel.topAnchor.constraint(equalTo: v.topAnchor, constant: 6),
            recordingTimerLabel.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -6),
        ])
        return v
    }()

    private lazy var hintPill: UIView = {
        let v = UIView()
        v.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        v.layer.cornerRadius = 14
        v.translatesAutoresizingMaskIntoConstraints = false
        let label = UILabel()
        label.text = "Single swing · auto-trims to 1.5s"
        label.font = .preferredFont(forTextStyle: .footnote).bolded()
        label.textColor = .white
        label.translatesAutoresizingMaskIntoConstraints = false
        v.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -14),
            label.topAnchor.constraint(equalTo: v.topAnchor, constant: 6),
            label.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -6),
        ])
        return v
    }()

    private lazy var shutterButton: ShutterButton = {
        let s = ShutterButton()
        s.addAction(UIAction { [weak self] _ in self?.toggleRecording() }, for: .touchUpInside)
        return s
    }()

    private lazy var uploadButton: UIControl = makeGlassIconButton(
        systemName: "photo.on.rectangle.angled",
        accessibilityLabel: "Upload from library"
    ) { [weak self] in self?.presentPicker() }

    private lazy var flipButton: UIControl = makeGlassIconButton(
        systemName: "arrow.triangle.2.circlepath",
        accessibilityLabel: "Flip camera"
    ) { [weak self] in
        self?.camera.toggleCamera()
        self?.impact.impactOccurred()
    }

    private func makeGlassIconButton(systemName: String, accessibilityLabel: String, action: @escaping () -> Void) -> UIControl {
        let size: CGFloat = 52
        let container = UIControl()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.widthAnchor.constraint(equalToConstant: size).isActive = true
        container.heightAnchor.constraint(equalToConstant: size).isActive = true
        container.accessibilityLabel = accessibilityLabel

        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
        blur.translatesAutoresizingMaskIntoConstraints = false
        blur.layer.cornerRadius = size / 2
        blur.layer.cornerCurve = .continuous
        blur.layer.borderColor = UIColor.white.withAlphaComponent(0.18).cgColor
        blur.layer.borderWidth = 0.5
        blur.clipsToBounds = true
        blur.isUserInteractionEnabled = false
        container.addSubview(blur)

        let imageView = UIImageView(image: UIImage(
            systemName: systemName,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)
        ))
        imageView.tintColor = .white
        imageView.contentMode = .center
        imageView.isUserInteractionEnabled = false
        imageView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(imageView)

        NSLayoutConstraint.activate([
            blur.topAnchor.constraint(equalTo: container.topAnchor),
            blur.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            blur.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            blur.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            imageView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])

        container.addAction(UIAction { _ in action() }, for: .touchUpInside)
        container.addAction(UIAction { _ in
            UIView.animate(withDuration: 0.08) { container.alpha = 0.55 }
        }, for: .touchDown)
        let restore = UIAction { _ in
            UIView.animate(withDuration: 0.14) { container.alpha = 1 }
        }
        container.addAction(restore, for: .touchUpInside)
        container.addAction(restore, for: .touchUpOutside)
        container.addAction(restore, for: .touchCancel)
        return container
    }

    init(camera: any CameraCapturing = CameraService.shared) {
        self.camera = camera
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        layoutHierarchy()
        bindCamera()
        Task { await prepareCamera() }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        if previewState == .live {
            Task { await camera.startSession() }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        Task { await camera.stopSession() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        camera.previewLayer.frame = cameraView.bounds
    }

    private func layoutHierarchy() {
        view.addSubview(cameraView)
        cameraView.addSubview(topVignette)
        cameraView.addSubview(bottomVignette)
        view.addSubview(emptyStateView)
        view.addSubview(recordingPill)
        view.addSubview(flipButton)
        view.addSubview(uploadButton)
        view.addSubview(shutterButton)

        let emptyStack = UIStackView(arrangedSubviews: [emptyIcon, emptyTitle, emptySubtitle, settingsButton])
        emptyStack.axis = .vertical
        emptyStack.spacing = 12
        emptyStack.alignment = .center
        emptyStack.translatesAutoresizingMaskIntoConstraints = false
        emptyStateView.addSubview(emptyStack)

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            cameraView.topAnchor.constraint(equalTo: view.topAnchor),
            cameraView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cameraView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cameraView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            topVignette.topAnchor.constraint(equalTo: cameraView.topAnchor),
            topVignette.leadingAnchor.constraint(equalTo: cameraView.leadingAnchor),
            topVignette.trailingAnchor.constraint(equalTo: cameraView.trailingAnchor),
            topVignette.heightAnchor.constraint(equalToConstant: 140),

            bottomVignette.leadingAnchor.constraint(equalTo: cameraView.leadingAnchor),
            bottomVignette.trailingAnchor.constraint(equalTo: cameraView.trailingAnchor),
            bottomVignette.bottomAnchor.constraint(equalTo: cameraView.bottomAnchor),
            bottomVignette.heightAnchor.constraint(equalToConstant: 220),

            emptyStateView.topAnchor.constraint(equalTo: view.topAnchor),
            emptyStateView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emptyStateView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emptyStateView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyStack.centerXAnchor.constraint(equalTo: emptyStateView.centerXAnchor),
            emptyStack.centerYAnchor.constraint(equalTo: emptyStateView.centerYAnchor, constant: -40),
            emptyStack.leadingAnchor.constraint(greaterThanOrEqualTo: emptyStateView.leadingAnchor, constant: 32),
            emptyStack.trailingAnchor.constraint(lessThanOrEqualTo: emptyStateView.trailingAnchor, constant: -32),

            recordingPill.topAnchor.constraint(equalTo: safe.topAnchor, constant: 10),
            recordingPill.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            shutterButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            shutterButton.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -20),

            uploadButton.centerYAnchor.constraint(equalTo: shutterButton.centerYAnchor),
            uploadButton.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 32),

            flipButton.centerYAnchor.constraint(equalTo: shutterButton.centerYAnchor),
            flipButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -32),
        ])
    }

    private func bindCamera() {
        camera.recordingFinishedPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] url in self?.pushTrim(with: url) }
            .store(in: &cancellables)
        camera.errorPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] err in self?.presentError(err) }
            .store(in: &cancellables)
    }

    private func prepareCamera() async {
        previewState = .loading
        let granted = await camera.requestPermissions()
        guard granted else {
            previewState = .denied
            return
        }
        await camera.startSession()
        previewState = .live
    }

    private func applyPreviewState() {
        switch previewState {
        case .loading:
            emptyIcon.image = UIImage(systemName: "figure.golf")
            emptyIcon.removeAllSymbolEffects()
            emptyIcon.addSymbolEffect(.pulse, options: .repeat(.continuous))
            emptyTitle.text = "Getting the camera ready…"
            emptySubtitle.text = "We auto-detect the swing window. You can also import a clip."
            settingsButton.isHidden = true
            flipButton.isHidden = true
            shutterButton.isEnabled = false
            shutterButton.alpha = 0.45
            UIView.animate(withDuration: 0.25) {
                self.cameraView.alpha = 0
                self.emptyStateView.alpha = 1
            }
        case .denied:
            emptyIcon.removeAllSymbolEffects()
            emptyIcon.image = UIImage(systemName: "video.slash")
            emptyIcon.tintColor = DesignSystem.Colors.tertiaryLabel
            emptyTitle.text = "Camera access off"
            emptySubtitle.text = "Enable Camera in Settings to record. You can still upload from your library."
            settingsButton.isHidden = false
            flipButton.isHidden = true
            shutterButton.isEnabled = false
            shutterButton.alpha = 0.45
            UIView.animate(withDuration: 0.25) {
                self.cameraView.alpha = 0
                self.emptyStateView.alpha = 1
            }
        case .live:
            emptyIcon.removeAllSymbolEffects()
            flipButton.isHidden = false
            shutterButton.isEnabled = true
            shutterButton.alpha = 1
            UIView.animate(withDuration: 0.35, delay: 0.05, options: [.curveEaseOut]) {
                self.cameraView.alpha = 1
                self.emptyStateView.alpha = 0
            }
        }
    }

    private func toggleRecording() {
        guard previewState == .live else { return }
        if isRecording {
            stopRecording(reason: "manual")
        } else {
            heavy.impactOccurred()
            camera.startRecording()
            isRecording = true
            recordingStartedAt = Date()
            recordingTimerLabel.text = "0.0s"
            recordingPill.isHidden = false
            recordingPill.alpha = 0
            UIView.animate(withDuration: 0.2) { self.recordingPill.alpha = 1 }
            shutterButton.setRecording(true)
            startRecordingTick()
            UIView.animate(withDuration: 0.5, delay: 0, options: [.repeat, .autoreverse, .allowUserInteraction]) {
                self.recordingDot.alpha = 0.3
            }
        }
    }

    private func stopRecording(reason: String) {
        heavy.impactOccurred()
        camera.stopRecording()
        isRecording = false
        recordingTickTimer?.invalidate()
        recordingTickTimer = nil
        recordingStartedAt = nil
        recordingDot.layer.removeAllAnimations()
        recordingDot.alpha = 1
        UIView.animate(withDuration: 0.2) {
            self.recordingPill.alpha = 0
        } completion: { _ in
            self.recordingPill.isHidden = true
        }
        shutterButton.setRecording(false)
        AppLogger.info("recording stopped (\(reason))", category: .capture)
    }

    private func startRecordingTick() {
        recordingTickTimer?.invalidate()
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.handleRecordingTick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        recordingTickTimer = timer
    }

    @MainActor
    private func handleRecordingTick() {
        guard isRecording, let start = recordingStartedAt else { return }
        let elapsed = Date().timeIntervalSince(start)
        let capped = min(elapsed, Self.maxRecordingSeconds)
        recordingTimerLabel.text = String(format: "%.1fs", capped)
        if elapsed >= Self.maxRecordingSeconds {
            stopRecording(reason: "auto-stop at \(Self.maxRecordingSeconds)s")
        }
    }

    private func presentPicker() {
        impact.impactOccurred()
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .videos
        config.selectionLimit = 1
        config.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func pushTrim(with url: URL) {
        isRecording = false
        recordingTickTimer?.invalidate()
        recordingTickTimer = nil
        recordingPill.isHidden = true
        recordingDot.layer.removeAllAnimations()
        recordingDot.alpha = 1
        shutterButton.setRecording(false, animated: false)
        let vc = TrimViewController(sourceURL: url)
        vc.onTrimConfirmed = { [weak self] trimmedURL, metrics, club in
            self?.startAnalysis(url: trimmedURL, metrics: metrics, club: club)
        }
        navigationController?.pushViewController(vc, animated: true)
    }

    private func startAnalysis(url: URL, metrics: PoseMetrics, club: String) {
        let processing = ProcessingViewController(videoURL: url, poseMetrics: metrics, club: club)
        processing.onComplete = { [weak self] analysis, videoURL, metrics, club in
            self?.persistAndPresent(analysis: analysis, videoURL: videoURL, metrics: metrics, club: club)
        }
        navigationController?.pushViewController(processing, animated: true)
    }

    private func persistAndPresent(analysis: SwingAnalysis, videoURL: URL, metrics: PoseMetrics, club: String) {
        AuthService.shared.ensureCurrentUserRow()
        var persistedSession: Session?
        if let userId = AuthService.shared.currentUser?.id {
            do {
                let analysisJSON = try String(data: JSONEncoder().encode(analysis), encoding: .utf8) ?? "{}"
                let poseJSON = try String(data: JSONEncoder().encode(metrics), encoding: .utf8) ?? "{}"
                let docsDir = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                let dest = docsDir.appendingPathComponent("sessions/\(UUID().uuidString).mp4")
                try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                if FileManager.default.fileExists(atPath: videoURL.path) {
                    try? FileManager.default.moveItem(at: videoURL, to: dest)
                }
                let record = SessionRecord(
                    id: UUID().uuidString,
                    userId: userId,
                    videoPath: dest.lastPathComponent,
                    club: club,
                    analysisJSON: analysisJSON,
                    poseMetricsJSON: poseJSON,
                    createdAt: Date()
                )
                try DatabaseManager.shared.insertSession(record)
                persistedSession = try record.toSession()
            } catch {
                AppLogger.error("session persist failed: \(error)", category: .library)
            }
        }
        let session = persistedSession ?? Session(
            id: UUID().uuidString,
            userId: AuthService.shared.currentUser?.id ?? "",
            videoPath: "",
            club: club,
            analysis: analysis,
            poseMetrics: metrics,
            createdAt: Date()
        )
        let scorecard = ScorecardViewController(session: session, context: .fromRecord)
        scorecard.onReanalyze = { [weak self] in
            self?.navigationController?.popToRootViewController(animated: true)
        }
        if let nav = navigationController, let root = nav.viewControllers.first {
            nav.setViewControllers([root, scorecard], animated: true)
        }
    }

    private func presentError(_ error: any Error) {
        let alert = UIAlertController(title: "Camera trouble", message: String(describing: error), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

extension RecordViewController: PHPickerViewControllerDelegate {
    nonisolated func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        let provider = results.first?.itemProvider
        Task { @MainActor in picker.dismiss(animated: true) }
        guard let provider else { return }
        let typeIdentifier = "public.movie"
        guard provider.hasItemConformingToTypeIdentifier(typeIdentifier) else { return }
        provider.loadFileRepresentation(forTypeIdentifier: typeIdentifier) { [weak self] url, error in
            guard let url else {
                AppLogger.error("picker load failed: \(error?.localizedDescription ?? "nil")", category: .capture)
                return
            }
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent("import-\(UUID().uuidString).mov")
            try? FileManager.default.copyItem(at: url, to: dest)
            Task { @MainActor [weak self] in
                self?.pushTrim(with: dest)
            }
        }
    }
}

@MainActor
final class GradientView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    private var gradient: CAGradientLayer { layer as! CAGradientLayer }
    var colors: [CGColor]? {
        get { gradient.colors as? [CGColor] }
        set { gradient.colors = newValue }
    }
    var startPoint: CGPoint {
        get { gradient.startPoint }
        set { gradient.startPoint = newValue }
    }
    var endPoint: CGPoint {
        get { gradient.endPoint }
        set { gradient.endPoint = newValue }
    }
}
