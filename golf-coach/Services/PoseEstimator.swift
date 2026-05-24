import AVFoundation
import CoreImage
import Foundation
import Vision
import simd

struct PoseFrame: Sendable {
    let timestamp: TimeInterval
    let leftShoulder: SIMD3<Float>?
    let rightShoulder: SIMD3<Float>?
    let leftHip: SIMD3<Float>?
    let rightHip: SIMD3<Float>?
    let leftWrist: SIMD3<Float>?
    let rightWrist: SIMD3<Float>?
    let centerHead: SIMD3<Float>?
}

protocol PoseEstimating: AnyObject, Sendable {
    func estimateMetrics(for asset: AVURLAsset, sampledTimes: [CMTime]?) async throws -> PoseMetrics
    func sampleSwingWindow(in asset: AVURLAsset, sampleCount: Int) async throws -> CMTimeRange?
}

actor PoseEstimator: PoseEstimating {
    static let shared = PoseEstimator()

    private init() {}

    func estimateMetrics(for asset: AVURLAsset, sampledTimes: [CMTime]? = nil) async throws -> PoseMetrics {
        let frames = try await extractPoseFrames(asset: asset, sampledTimes: sampledTimes)
        if frames.count < 5 {
            AppLogger.warning("pose: too few frames (\(frames.count)) — returning zero metrics", category: .vision)
            return .zero
        }
        return derive(from: frames)
    }

    func sampleSwingWindow(in asset: AVURLAsset, sampleCount: Int = 24) async throws -> CMTimeRange? {
        let duration = try await asset.load(.duration)
        let durationSeconds = duration.seconds
        guard durationSeconds > 0.5 else { return nil }
        let step = durationSeconds / Double(sampleCount)
        let times = (0..<sampleCount).map { CMTime(seconds: Double($0) * step + step / 2, preferredTimescale: 600) }

        let frames = try await extractPoseFrames(asset: asset, sampledTimes: times)
        guard frames.count >= 6 else { return nil }

        var bestIndex = 0
        var bestSpeed: Float = 0
        for i in 1..<frames.count {
            guard let p0 = frames[i - 1].leftWrist, let p1 = frames[i].leftWrist else { continue }
            let dt = Float(frames[i].timestamp - frames[i - 1].timestamp)
            guard dt > 0 else { continue }
            let v = simd_length(p1 - p0) / dt
            if v > bestSpeed {
                bestSpeed = v
                bestIndex = i
            }
        }
        let center = frames[bestIndex].timestamp
        let halfWindow = 0.75
        let start = max(0, center - halfWindow)
        let end = min(durationSeconds, center + halfWindow)
        let startTime = CMTime(seconds: start, preferredTimescale: 600)
        let endTime = CMTime(seconds: end, preferredTimescale: 600)
        return CMTimeRange(start: startTime, end: endTime)
    }

    private func extractPoseFrames(asset: AVURLAsset, sampledTimes: [CMTime]?) async throws -> [PoseFrame] {
        let duration = try await asset.load(.duration).seconds
        guard duration > 0 else { return [] }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.02, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.02, preferredTimescale: 600)

        let times: [CMTime]
        if let sampledTimes { times = sampledTimes } else {
            let frameCount = max(12, min(45, Int(duration * 30)))
            let step = duration / Double(frameCount)
            times = (0..<frameCount).map { CMTime(seconds: Double($0) * step + step / 2, preferredTimescale: 600) }
        }

        var frames: [PoseFrame] = []
        var skippedDueToUnsupported = false

        for time in times {
            let cgImage: CGImage
            do {
                cgImage = try await generator.image(at: time).image
            } catch {
                continue
            }
            let request = VNDetectHumanBodyPose3DRequest()
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch let err as NSError {
                if err.domain == "com.apple.vis" || err.domain == VNErrorDomain {
                    skippedDueToUnsupported = true
                    AppLogger.warning("pose request unsupported on this device: \(err.localizedDescription)", category: .vision)
                    break
                }
                continue
            }
            guard let observation = request.results?.first else { continue }
            let frame = PoseFrame(
                timestamp: time.seconds,
                leftShoulder: point(observation, .leftShoulder),
                rightShoulder: point(observation, .rightShoulder),
                leftHip: point(observation, .leftHip),
                rightHip: point(observation, .rightHip),
                leftWrist: point(observation, .leftWrist),
                rightWrist: point(observation, .rightWrist),
                centerHead: point(observation, .centerHead)
            )
            frames.append(frame)
        }

        if skippedDueToUnsupported { return [] }
        return frames
    }

    private func point(_ obs: VNHumanBodyPose3DObservation, _ joint: VNHumanBodyPose3DObservation.JointName) -> SIMD3<Float>? {
        do {
            let p = try obs.recognizedPoint(joint)
            let column = p.position.columns.3
            return SIMD3<Float>(column.x, column.y, column.z)
        } catch {
            return nil
        }
    }

    private func derive(from frames: [PoseFrame]) -> PoseMetrics {
        var wristVels: [Float] = [0]
        for i in 1..<frames.count {
            let p0 = frames[i - 1].leftWrist ?? .zero
            let p1 = frames[i].leftWrist ?? .zero
            let dt = Float(frames[i].timestamp - frames[i - 1].timestamp)
            let v = dt > 0 ? simd_length(p1 - p0) / dt : 0
            wristVels.append(v)
        }

        let stableThreshold: Float = 0.05
        let stableWindow = 4
        var addressIdx = 0
        for i in 0..<(wristVels.count - stableWindow) {
            let slice = wristVels[i..<(i + stableWindow)]
            if slice.allSatisfy({ $0 < stableThreshold }) {
                addressIdx = min(i + stableWindow, frames.count - 1)
                break
            }
        }

        var impactIdx = addressIdx
        var maxVel: Float = 0
        for i in addressIdx..<wristVels.count {
            if wristVels[i] > maxVel {
                maxVel = wristVels[i]
                impactIdx = i
            }
        }
        if impactIdx == addressIdx { impactIdx = min(frames.count - 1, addressIdx + 1) }

        var topIdx = addressIdx
        var maxY: Float = frames[addressIdx].leftWrist?.y ?? -Float.greatestFiniteMagnitude
        for i in addressIdx...impactIdx {
            if let y = frames[i].leftWrist?.y, y > maxY {
                maxY = y
                topIdx = i
            }
        }

        let tempoSec = max(0, frames[impactIdx].timestamp - frames[addressIdx].timestamp)
        let tempoMs = Int(tempoSec * 1000)
        let backswingSec = max(0, frames[topIdx].timestamp - frames[addressIdx].timestamp)
        let backswingMs = Int(backswingSec * 1000)
        let downswingSec = max(0, frames[impactIdx].timestamp - frames[topIdx].timestamp)
        let downswingMs = Int(downswingSec * 1000)

        let backFrames = max(1, topIdx - addressIdx)
        let downFrames = max(1, impactIdx - topIdx)
        let bdRatio = Float(backFrames) / Float(downFrames)

        let shoulderTurn = projectedAngleDelta(
            frames[addressIdx].leftShoulder,
            frames[addressIdx].rightShoulder,
            frames[topIdx].leftShoulder,
            frames[topIdx].rightShoulder
        )
        let hipTurn = projectedAngleDelta(
            frames[addressIdx].leftHip,
            frames[addressIdx].rightHip,
            frames[topIdx].leftHip,
            frames[topIdx].rightHip
        )

        let swayMeters: Float
        if let headAddr = frames[addressIdx].centerHead, let headTop = frames[topIdx].centerHead {
            swayMeters = abs(headTop.x - headAddr.x)
        } else {
            swayMeters = 0
        }
        let swayCm = swayMeters * 100

        let plane: Float
        if let shoulder = frames[addressIdx].leftShoulder, let wristTop = frames[topIdx].leftWrist {
            let v = wristTop - shoulder
            let ground = sqrt(v.x * v.x + v.z * v.z)
            plane = abs(atan2(v.y, ground)) * 180 / .pi
        } else {
            plane = 0
        }

        return PoseMetrics(
            tempoMs: tempoMs,
            backswingMs: backswingMs,
            downswingMs: downswingMs,
            backswingDownswingRatio: bdRatio,
            shoulderTurnDeg: shoulderTurn,
            hipTurnDeg: hipTurn,
            headSwayCm: swayCm,
            planeDeg: plane,
            peakWristSpeedMps: maxVel
        )
    }

    private func projectedAngleDelta(
        _ lA: SIMD3<Float>?, _ rA: SIMD3<Float>?,
        _ lB: SIMD3<Float>?, _ rB: SIMD3<Float>?
    ) -> Float {
        guard let lA, let rA, let lB, let rB else { return 0 }
        let a = SIMD2<Float>(lA.x - rA.x, lA.z - rA.z)
        let b = SIMD2<Float>(lB.x - rB.x, lB.z - rB.z)
        let angA = atan2(a.y, a.x)
        let angB = atan2(b.y, b.x)
        let delta = abs(angB - angA)
        let wrapped = min(delta, abs(2 * .pi - delta))
        return wrapped * 180 / .pi
    }
}
