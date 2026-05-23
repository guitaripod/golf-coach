import AVFoundation
import CoreImage
import UIKit

protocol VideoProcessing: AnyObject, Sendable {
    func thumbnails(for asset: AVURLAsset, count: Int, maxSize: CGSize) async throws -> [UIImage]
    func exportTrimmedH264(asset: AVURLAsset, timeRange: CMTimeRange) async throws -> URL
}

enum VideoProcessorError: Error, CustomStringConvertible {
    case noVideoTrack
    case exportFailed(String)
    case exportCancelled

    var description: String {
        switch self {
        case .noVideoTrack: return "No video track"
        case .exportFailed(let s): return "Export failed: \(s)"
        case .exportCancelled: return "Export cancelled"
        }
    }
}

final class VideoProcessor: VideoProcessing, @unchecked Sendable {
    static let shared = VideoProcessor()

    private init() {}

    func thumbnails(for asset: AVURLAsset, count: Int, maxSize: CGSize) async throws -> [UIImage] {
        let duration = try await asset.load(.duration).seconds
        guard duration > 0 else { return [] }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = maxSize
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.05, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.05, preferredTimescale: 600)

        let step = duration / Double(max(1, count - 1))
        let times = (0..<count).map { CMTime(seconds: Double($0) * step, preferredTimescale: 600) }

        var images: [(CMTime, UIImage)] = []
        for try await result in generator.images(for: times) {
            switch result {
            case .success(requestedTime: let req, image: let cg, actualTime: _):
                images.append((req, UIImage(cgImage: cg)))
            case .failure(requestedTime: _, error: let err):
                AppLogger.warning("thumbnail failed: \(err)", category: .capture)
            }
        }
        return images.sorted { $0.0.seconds < $1.0.seconds }.map { $0.1 }
    }

    func exportTrimmedH264(asset: AVURLAsset, timeRange: CMTimeRange) async throws -> URL {
        guard try await asset.load(.tracks).first(where: { $0.mediaType == .video }) != nil else {
            throw VideoProcessorError.noVideoTrack
        }
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("export-\(UUID().uuidString).mp4")

        guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPreset1920x1080) else {
            throw VideoProcessorError.exportFailed("cannot create export session")
        }
        export.timeRange = timeRange
        export.shouldOptimizeForNetworkUse = true

        do {
            try await export.export(to: outputURL, as: .mp4)
            AppLogger.info("export complete: \(outputURL.lastPathComponent)", category: .capture)
            return outputURL
        } catch {
            throw VideoProcessorError.exportFailed(String(describing: error))
        }
    }
}
