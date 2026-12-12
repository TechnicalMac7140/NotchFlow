import AppKit
import Foundation

/// Reads the system "Now Playing" session and sends transport commands.
/// This is what reaches Safari (YouTube), Podcasts, VLC and every player that
/// publishes to the system; AppleScript only knows Spotify and Music.
/// MediaRemote is a system framework, loaded at runtime: no link at build time.
final class MediaRemoteService {
    static let shared = MediaRemoteService()

    enum Command: Int32 {
        case play = 0
        case pause = 1
        case toggle = 2
        case next = 4
        case previous = 5
    }

    private typealias GetInfo = @convention(c) (DispatchQueue, @escaping @convention(block) (CFDictionary?) -> Void) -> Void
    private typealias GetName = @convention(c) (DispatchQueue, @escaping @convention(block) (CFString?) -> Void) -> Void
    private typealias SendCommand = @convention(c) (Int32, CFDictionary?) -> Bool
    private typealias SetElapsed = @convention(c) (Double) -> Void

    private let getInfo: GetInfo?
    private let getName: GetName?
    private let sendCommand: SendCommand?
    private let setElapsed: SetElapsed?

    private init() {
        let path = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
        guard let handle = dlopen(path, RTLD_NOW) else {
            getInfo = nil
            getName = nil
            sendCommand = nil
            setElapsed = nil
            return
        }

        func symbol<T>(_ name: String, as type: T.Type) -> T? {
            guard let pointer = dlsym(handle, name) else { return nil }
            return unsafeBitCast(pointer, to: T.self)
        }

        getInfo = symbol("MRMediaRemoteGetNowPlayingInfo", as: GetInfo.self)
        getName = symbol("MRMediaRemoteGetNowPlayingApplicationDisplayName", as: GetName.self)
        sendCommand = symbol("MRMediaRemoteSendCommand", as: SendCommand.self)
        setElapsed = symbol("MRMediaRemoteSetElapsedTime", as: SetElapsed.self)
    }

    var isAvailable: Bool { getInfo != nil }

    func snapshot() async -> MediaRemoteSnapshot? {
        guard let getInfo else { return nil }

        let info: [String: Any] = await withCheckedContinuation { continuation in
            getInfo(DispatchQueue.main) { dictionary in
                continuation.resume(returning: dictionary as? [String: Any] ?? [:])
            }
        }

        guard let title = info["kMRMediaRemoteNowPlayingInfoTitle"] as? String,
              !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }

        let artist = info["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? ""
        let album = info["kMRMediaRemoteNowPlayingInfoAlbum"] as? String ?? ""
        let elapsed = (info["kMRMediaRemoteNowPlayingInfoElapsedTime"] as? NSNumber)?.doubleValue ?? 0
        let duration = (info["kMRMediaRemoteNowPlayingInfoDuration"] as? NSNumber)?.doubleValue ?? 0
        let rate = (info["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? NSNumber)?.doubleValue ?? 0
        let artwork = info["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data
        let app = await applicationName() ?? "Application"

        return MediaRemoteSnapshot(
            title: title,
            artist: artist,
            album: album,
            isPlaying: rate > 0,
            position: elapsed,
            duration: duration,
            artwork: artwork,
            appName: app
        )
    }

    func send(_ command: Command) {
        _ = sendCommand?(command.rawValue, nil)
    }

    func setElapsedTime(_ seconds: Double) {
        setElapsed?(max(0, seconds))
    }

    private func applicationName() async -> String? {
        guard let getName else { return nil }
        return await withCheckedContinuation { continuation in
            getName(DispatchQueue.main) { name in
                continuation.resume(returning: name as String?)
            }
        }
    }
}

struct MediaRemoteSnapshot {
    var title: String
    var artist: String
    var album: String
    var isPlaying: Bool
    var position: Double
    var duration: Double
    var artwork: Data?
    var appName: String
}
