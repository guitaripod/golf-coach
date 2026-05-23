import AVFoundation
import Combine
import UIKit

protocol CameraCapturing: AnyObject, Sendable {
    var previewLayer: AVCaptureVideoPreviewLayer { get }
    var recordingFinishedPublisher: PassthroughSubject<URL, Never> { get }
    var errorPublisher: PassthroughSubject<any Error, Never> { get }
    var supportsHardwareCameraControl: Bool { get }
    func requestPermissions() async -> Bool
    func startSession() async
    func stopSession() async
    func startRecording()
    func stopRecording()
    func toggleCamera()
}

enum CameraError: Error, CustomStringConvertible {
    case permissionDenied
    case noVideoDevice
    case cannotConfigure(String)
    case recordingAlreadyActive

    var description: String {
        switch self {
        case .permissionDenied: return "Camera permission denied."
        case .noVideoDevice: return "No video device available."
        case .cannotConfigure(let s): return "Capture session: \(s)"
        case .recordingAlreadyActive: return "Recording already active."
        }
    }
}

final class CameraService: NSObject, CameraCapturing, @unchecked Sendable {
    static let shared = CameraService()

    let recordingFinishedPublisher = PassthroughSubject<URL, Never>()
    let errorPublisher = PassthroughSubject<any Error, Never>()

    private let session = AVCaptureSession()
    private let movieOutput = AVCaptureMovieFileOutput()
    private let queue = DispatchQueue(label: "camera-service.session-queue", qos: .userInitiated)
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var rotationObservation: NSKeyValueObservation?
    private var activeInput: AVCaptureDeviceInput?
    private var didConfigure = false
    private(set) lazy var previewLayer: AVCaptureVideoPreviewLayer = {
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        return layer
    }()

    var supportsHardwareCameraControl: Bool { session.supportsControls }

    private override init() {
        super.init()
    }

    func requestPermissions() async -> Bool {
        await withCheckedContinuation { (cc: CheckedContinuation<Bool, Never>) in
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: cc.resume(returning: true)
            case .notDetermined: AVCaptureDevice.requestAccess(for: .video) { cc.resume(returning: $0) }
            default: cc.resume(returning: false)
            }
        }
    }

    func startSession() async {
        await withCheckedContinuation { (cc: CheckedContinuation<Void, Never>) in
            queue.async { [weak self] in
                guard let self else { cc.resume(); return }
                if !self.didConfigure {
                    do {
                        try self.configureSession()
                        self.didConfigure = true
                    } catch {
                        self.errorPublisher.send(error)
                        cc.resume()
                        return
                    }
                }
                if !self.session.isRunning {
                    self.session.startRunning()
                }
                cc.resume()
            }
        }
    }

    func stopSession() async {
        await withCheckedContinuation { (cc: CheckedContinuation<Void, Never>) in
            queue.async { [weak self] in
                self?.session.stopRunning()
                cc.resume()
            }
        }
    }

    func startRecording() {
        queue.async { [weak self] in
            guard let self else { return }
            guard !self.movieOutput.isRecording else {
                self.errorPublisher.send(CameraError.recordingAlreadyActive)
                return
            }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("capture-\(UUID().uuidString).mov")
            self.movieOutput.movieFragmentInterval = .invalid
            self.movieOutput.startRecording(to: url, recordingDelegate: self)
        }
    }

    func stopRecording() {
        queue.async { [weak self] in
            guard let self, self.movieOutput.isRecording else { return }
            self.movieOutput.stopRecording()
        }
    }

    func toggleCamera() {
        queue.async { [weak self] in
            guard let self, let currentInput = self.activeInput else { return }
            let nextPosition: AVCaptureDevice.Position = currentInput.device.position == .back ? .front : .back
            guard let nextDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: nextPosition),
                  let nextInput = try? AVCaptureDeviceInput(device: nextDevice) else { return }
            self.session.beginConfiguration()
            self.session.removeInput(currentInput)
            if self.session.canAddInput(nextInput) {
                self.session.addInput(nextInput)
                self.activeInput = nextInput
                self.installRotationCoordinator(for: nextDevice)
            } else {
                self.session.addInput(currentInput)
            }
            self.session.commitConfiguration()
        }
    }

    private func configureSession() throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if session.canSetSessionPreset(.hd1920x1080) {
            session.sessionPreset = .hd1920x1080
        } else if session.canSetSessionPreset(.high) {
            session.sessionPreset = .high
        }

        guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            throw CameraError.noVideoDevice
        }
        let videoInput = try AVCaptureDeviceInput(device: videoDevice)
        guard session.canAddInput(videoInput) else { throw CameraError.cannotConfigure("cannot add video input") }
        session.addInput(videoInput)
        activeInput = videoInput

        guard session.canAddOutput(movieOutput) else { throw CameraError.cannotConfigure("cannot add movie output") }
        session.addOutput(movieOutput)
        if let connection = movieOutput.connection(with: .video) {
            connection.preferredVideoStabilizationMode = .auto
            if movieOutput.availableVideoCodecTypes.contains(.hevc) {
                movieOutput.setOutputSettings([AVVideoCodecKey: AVVideoCodecType.hevc], for: connection)
            }
        }
        installRotationCoordinator(for: videoDevice)
    }

    private func installRotationCoordinator(for device: AVCaptureDevice) {
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: previewLayer)
        rotationCoordinator = coordinator
        rotationObservation = coordinator.observe(\.videoRotationAngleForHorizonLevelCapture, options: [.initial, .new]) { [weak self] coord, _ in
            guard let self else { return }
            let captureAngle = coord.videoRotationAngleForHorizonLevelCapture
            let previewAngle = coord.videoRotationAngleForHorizonLevelPreview
            self.queue.async {
                if let conn = self.movieOutput.connection(with: .video), conn.isVideoRotationAngleSupported(captureAngle) {
                    conn.videoRotationAngle = captureAngle
                }
                if let previewConn = self.previewLayer.connection,
                   previewConn.isVideoRotationAngleSupported(previewAngle) {
                    previewConn.videoRotationAngle = previewAngle
                }
            }
        }
    }
}

extension CameraService: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: (any Error)?
    ) {
        if let error {
            AppLogger.error("recording failed: \(error)", category: .capture)
            errorPublisher.send(error)
        } else {
            AppLogger.info("recording saved to \(outputFileURL.lastPathComponent)", category: .capture)
            recordingFinishedPublisher.send(outputFileURL)
        }
    }
}
