import AVFoundation
import UIKit

@MainActor
final class ThumbnailCache {
    static let shared = ThumbnailCache()

    private let memory: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 256
        return c
    }()
    private let diskDir: URL
    private var inflight: [String: Task<UIImage?, Never>] = [:]

    private init() {
        let caches = (try? FileManager.default.url(
            for: .cachesDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? FileManager.default.temporaryDirectory
        diskDir = caches.appendingPathComponent("golf-coach-thumbnails", isDirectory: true)
        try? FileManager.default.createDirectory(at: diskDir, withIntermediateDirectories: true)
    }

    func cached(sessionId: String) -> UIImage? {
        memory.object(forKey: sessionId as NSString)
    }

    func thumbnail(for session: Session) async -> UIImage? {
        if let img = memory.object(forKey: session.id as NSString) { return img }
        if let task = inflight[session.id] { return await task.value }
        let task = Task<UIImage?, Never> { [diskDir] in
            let diskURL = diskDir.appendingPathComponent("\(session.id).jpg")
            if let data = await Self.readFile(url: diskURL), let img = UIImage(data: data) {
                return img
            }
            guard let videoURL = session.videoFileURL() else { return nil }
            guard let data = await Self.generate(videoURL: videoURL) else { return nil }
            await Self.writeFile(data: data, url: diskURL)
            return UIImage(data: data)
        }
        inflight[session.id] = task
        let result = await task.value
        inflight[session.id] = nil
        if let img = result {
            memory.setObject(img, forKey: session.id as NSString)
        }
        return result
    }

    func invalidate(sessionId: String) {
        memory.removeObject(forKey: sessionId as NSString)
        let url = diskDir.appendingPathComponent("\(sessionId).jpg")
        try? FileManager.default.removeItem(at: url)
    }

    func purgeDisk() {
        try? FileManager.default.removeItem(at: diskDir)
        try? FileManager.default.createDirectory(at: diskDir, withIntermediateDirectories: true)
        memory.removeAllObjects()
    }

    private nonisolated static func readFile(url: URL) async -> Data? {
        await Task.detached(priority: .userInitiated) {
            try? Data(contentsOf: url)
        }.value
    }

    private nonisolated static func writeFile(data: Data, url: URL) async {
        await Task.detached(priority: .background) {
            try? data.write(to: url, options: [.atomic])
        }.value
    }

    private nonisolated static func generate(videoURL: URL) async -> Data? {
        await Task.detached(priority: .userInitiated) {
            let asset = AVURLAsset(url: videoURL)
            do {
                let duration = try await asset.load(.duration).seconds
                guard duration > 0 else { return nil }
                let time = CMTime(seconds: max(0.05, duration * 0.45), preferredTimescale: 600)
                let generator = AVAssetImageGenerator(asset: asset)
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 360, height: 360)
                generator.requestedTimeToleranceBefore = CMTime(seconds: 0.08, preferredTimescale: 600)
                generator.requestedTimeToleranceAfter = CMTime(seconds: 0.08, preferredTimescale: 600)
                let (cgImage, _) = try await generator.image(at: time)
                return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.7)
            } catch {
                AppLogger.warning("thumbnail generate failed: \(error)", category: .library)
                return nil
            }
        }.value
    }
}
