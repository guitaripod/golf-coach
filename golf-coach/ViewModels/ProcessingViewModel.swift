import Combine
import Foundation

@MainActor
final class ProcessingViewModel {
    let stagePublisher = PassthroughSubject<(AnalyzeStage, Double), Never>()
    let liveNotesPublisher = PassthroughSubject<String, Never>()
    let resultPublisher = PassthroughSubject<SwingAnalysis, Never>()
    let failurePublisher = PassthroughSubject<String, Never>()

    private let analysis: any AnalysisProviding
    private let auth: any AuthProviding
    private let liveActivity = LiveActivityCoordinator()
    private var task: Task<Void, Never>?

    private(set) var currentStage: AnalyzeStage = .preparing
    private(set) var currentProgress: Double = 0
    private(set) var notes: [String] = []

    init(
        analysis: any AnalysisProviding = SwingAnalysisService.shared,
        auth: any AuthProviding = AuthService.shared
    ) {
        self.analysis = analysis
        self.auth = auth
    }

    func start(videoURL: URL, poseMetrics: PoseMetrics, club: String) {
        cancel()
        liveActivity.start(club: club)
        guard let token = auth.token() else {
            failurePublisher.send("Not signed in")
            return
        }
        let analysis = self.analysis
        task = Task { [weak self] in
            guard let self else { return }
            do {
                for try await event in analysis.analyze(videoURL: videoURL, poseMetrics: poseMetrics, club: club, token: token) {
                    if Task.isCancelled { break }
                    switch event {
                    case .stage(let stage, let progress):
                        self.currentStage = stage
                        self.currentProgress = max(self.currentProgress, progress)
                        self.stagePublisher.send((stage, self.currentProgress))
                        await self.liveActivity.update(stage: stage, progress: self.currentProgress, note: self.notes.last ?? "")
                    case .log(let text):
                        let trimmed = text.replacingOccurrences(of: "\n", with: " ")
                        self.notes.append(trimmed)
                        if self.notes.count > 60 { self.notes.removeFirst(self.notes.count - 60) }
                        self.liveNotesPublisher.send(trimmed)
                    case .result(let analysisResult):
                        self.resultPublisher.send(analysisResult)
                        await self.liveActivity.finish(finalNote: "Scorecard ready", success: true)
                        return
                    case .failure(let message):
                        self.failurePublisher.send(message)
                        await self.liveActivity.finish(finalNote: message, success: false)
                        return
                    }
                }
            } catch is CancellationError {
                await self.liveActivity.finish(finalNote: "Cancelled", success: false)
            } catch {
                AppLogger.error("analyze stream failed: \(error)", category: .analysis)
                self.failurePublisher.send(String(describing: error))
                await self.liveActivity.finish(finalNote: "Failed", success: false)
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    deinit {
        task?.cancel()
    }
}
