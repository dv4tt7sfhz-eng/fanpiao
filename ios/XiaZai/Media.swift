import AVFoundation
import Photos
import UIKit

/// 分开下载的视频流和音频流 → 一个 MP4（不转码，直接拼）
enum Muxer {
    struct MuxError: LocalizedError {
        let msg: String
        var errorDescription: String? { msg }
    }

    static func merge(video: URL, audio: URL, to out: URL) async throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("mux-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }
        // B站 的分片文件扩展名是 .m4s，系统不认：换成 .mp4 / .m4a 再读
        let v = tmp.appendingPathComponent("v.mp4"), a = tmp.appendingPathComponent("a.m4a")
        if (try? fm.linkItem(at: video, to: v)) == nil { try fm.copyItem(at: video, to: v) }
        if (try? fm.linkItem(at: audio, to: a)) == nil { try fm.copyItem(at: audio, to: a) }

        let va = AVURLAsset(url: v), aa = AVURLAsset(url: a)
        guard let vt = try await va.loadTracks(withMediaType: .video).first else { throw MuxError(msg: "视频文件里没有画面") }
        let at = try await aa.loadTracks(withMediaType: .audio).first
        let vDur = try await va.load(.duration)
        let comp = AVMutableComposition()
        guard let cv = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw MuxError(msg: "合并失败")
        }
        try cv.insertTimeRange(CMTimeRange(start: .zero, duration: vDur), of: vt, at: .zero)
        cv.preferredTransform = try await vt.load(.preferredTransform)
        if let at {
            let aDur = try await aa.load(.duration)
            if let ca = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                try ca.insertTimeRange(CMTimeRange(start: .zero, duration: CMTimeMinimum(vDur, aDur)), of: at, at: .zero)
            }
        }
        guard let ex = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetPassthrough) else {
            throw MuxError(msg: "这个视频格式手机合并不了")
        }
        ex.shouldOptimizeForNetworkUse = true
        try? fm.removeItem(at: out)
        try await ex.export(to: out, as: .mp4)
    }
}

enum PhotoSaver {
    struct SaveError: LocalizedError {
        let msg: String
        var errorDescription: String? { msg }
    }

    static func canSaveVideo(_ url: URL) -> Bool {
        UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(url.path)
    }

    static func save(_ url: URL, isVideo: Bool) async throws {
        let st = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard st == .authorized || st == .limited else {
            throw SaveError(msg: "没有相册权限：在 设置 → 下载器 → 照片 里打开「仅添加照片」")
        }
        try await PHPhotoLibrary.shared().performChanges {
            if isVideo {
                PHAssetCreationRequest.creationRequestForAssetFromVideo(atFileURL: url)
            } else {
                PHAssetCreationRequest.creationRequestForAssetFromImage(atFileURL: url)
            }
        }
    }
}
