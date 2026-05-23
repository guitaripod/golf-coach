import ActivityKit
import Foundation

final class LiveActivityCoordinator: @unchecked Sendable {
    private let lock = NSLock()
    private var activity: Activity<AnalysisAttributes>?

    func start(club: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            AppLogger.info("live activities disabled", category: .liveactivity)
            return
        }
        let attributes = AnalysisAttributes(club: club)
        let initial = AnalysisAttributes.ContentState(stage: "preparing", progress: 0.05, note: "")
        do {
            let started = try Activity<AnalysisAttributes>.request(
                attributes: attributes,
                content: .init(state: initial, staleDate: Date().addingTimeInterval(120)),
                pushType: nil
            )
            lock.withLock { activity = started }
            AppLogger.info("live activity started", category: .liveactivity)
        } catch {
            AppLogger.error("live activity request failed: \(error)", category: .liveactivity)
        }
    }

    func update(stage: AnalyzeStage, progress: Double, note: String) async {
        let act = lock.withLock { activity }
        guard let act else { return }
        let state = AnalysisAttributes.ContentState(stage: stage.rawValue, progress: progress, note: note)
        await act.update(.init(state: state, staleDate: Date().addingTimeInterval(60)))
    }

    func finish(finalNote: String, success: Bool) async {
        let act = lock.withLock { activity }
        guard let act else { return }
        let finalProgress = success ? 1.0 : act.content.state.progress
        let state = AnalysisAttributes.ContentState(
            stage: success ? "complete" : "failed",
            progress: finalProgress,
            note: finalNote
        )
        await act.end(.init(state: state, staleDate: nil), dismissalPolicy: .after(Date().addingTimeInterval(8)))
        lock.withLock { activity = nil }
    }
}
