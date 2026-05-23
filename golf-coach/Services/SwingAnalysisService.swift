import Combine
import Foundation

enum AnalyzeStage: String, Codable, Sendable {
    case preparing
    case callingGemini = "calling_gemini"
    case streaming
    case finalizing

    init(serverString: String) {
        switch serverString {
        case "preparing", "uploading", "uploading_to_gemini": self = .preparing
        case "calling_gemini", "file_processing": self = .callingGemini
        case "streaming", "model_pass": self = .streaming
        case "finalizing", "complete": self = .finalizing
        default: self = .preparing
        }
    }

    var displayTitle: String {
        switch self {
        case .preparing: "Packaging the clip"
        case .callingGemini: "Sending to coach"
        case .streaming: "Reading the swing"
        case .finalizing: "Composing scorecard"
        }
    }

    var symbol: String {
        switch self {
        case .preparing: "shippingbox"
        case .callingGemini: "antenna.radiowaves.left.and.right"
        case .streaming: "waveform"
        case .finalizing: "checkmark.seal"
        }
    }

    var orderIndex: Int {
        switch self {
        case .preparing: 0
        case .callingGemini: 1
        case .streaming: 2
        case .finalizing: 3
        }
    }

    static let canonicalOrder: [AnalyzeStage] = [.preparing, .callingGemini, .streaming, .finalizing]
}

enum AnalyzeEvent: Sendable {
    case stage(AnalyzeStage, Double)
    case log(String)
    case result(SwingAnalysis)
    case failure(String)
}

protocol AnalysisProviding: AnyObject, Sendable {
    func analyze(videoURL: URL, poseMetrics: PoseMetrics, club: String, token: String) -> AsyncThrowingStream<AnalyzeEvent, any Error>
}

final class SwingAnalysisService: AnalysisProviding, @unchecked Sendable {
    static let shared = SwingAnalysisService()

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 120
        config.waitsForConnectivity = true
        session = URLSession(configuration: config)
    }

    func analyze(
        videoURL: URL,
        poseMetrics: PoseMetrics,
        club: String,
        token: String
    ) -> AsyncThrowingStream<AnalyzeEvent, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                var receivedResult = false
                do {
                    let request = try buildRequest(videoURL: videoURL, poseMetrics: poseMetrics, club: club, token: token)
                    for try await event in session.sseEvents(for: request) {
                        switch event.name {
                        case "stage":
                            if let stage = decodeStage(event.data) {
                                continuation.yield(.stage(stage.0, stage.1))
                            }
                        case "log":
                            if let text = decodeText(event.data) {
                                continuation.yield(.log(text))
                            }
                        case "result":
                            if let analysis = decodeAnalysis(event.data) {
                                receivedResult = true
                                continuation.yield(.result(analysis))
                            } else {
                                continuation.yield(.failure("Couldn't decode analysis from the server."))
                                receivedResult = true
                            }
                        case "error":
                            if let message = decodeText(event.data) {
                                continuation.yield(.failure(message))
                                receivedResult = true
                            }
                        default:
                            continue
                        }
                    }
                    if !receivedResult {
                        continuation.yield(.failure("Connection closed before the scorecard arrived."))
                    }
                    continuation.finish()
                } catch {
                    continuation.yield(.failure(String(describing: error)))
                    continuation.finish()
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func buildRequest(videoURL: URL, poseMetrics: PoseMetrics, club: String, token: String) throws -> URLRequest {
        let url = Secrets.baseURL.appendingPathComponent("v1/analyze")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")

        var builder = MultipartBuilder()
        request.setValue(builder.contentType, forHTTPHeaderField: "Content-Type")
        let videoData = try Data(contentsOf: videoURL)
        builder.appendFile(name: "video", filename: "swing.mp4", mimeType: "video/mp4", data: videoData)
        let metricsJSON = try String(data: JSONEncoder().encode(poseMetrics), encoding: .utf8) ?? "{}"
        builder.appendField(name: "pose_metrics", value: metricsJSON)
        builder.appendField(name: "club", value: club)
        request.httpBody = builder.finalize()
        return request
    }

    private func decodeStage(_ data: String) -> (AnalyzeStage, Double)? {
        struct Payload: Decodable { let stage: String; let progress: Double? }
        guard let bytes = data.data(using: .utf8),
              let payload = try? JSONDecoder().decode(Payload.self, from: bytes) else { return nil }
        return (AnalyzeStage(serverString: payload.stage), payload.progress ?? 0)
    }

    private func decodeText(_ data: String) -> String? {
        struct Payload: Decodable { let text: String?; let message: String? }
        guard let bytes = data.data(using: .utf8),
              let payload = try? JSONDecoder().decode(Payload.self, from: bytes) else { return nil }
        return payload.text ?? payload.message
    }

    private func decodeAnalysis(_ data: String) -> SwingAnalysis? {
        guard let bytes = data.data(using: .utf8) else { return nil }
        do {
            return try JSONDecoder().decode(SwingAnalysis.self, from: bytes)
        } catch {
            let prefix = data.prefix(160).replacingOccurrences(of: "\n", with: "\\n")
            AppLogger.error("SwingAnalysis decode failed: \(error). data[0..<160]=\(prefix)", category: .analysis)
            return nil
        }
    }
}
