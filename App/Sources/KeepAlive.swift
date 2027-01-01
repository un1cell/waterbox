import AVFoundation

/// Plays silence so iOS keeps the app, and with it the local proxy, running
/// while other apps are in front. Fine for a sideloaded app; the App Store
/// would not accept it.
final class KeepAlive {
    private var player: AVAudioPlayer?
    private var observer: NSObjectProtocol?

    func start() {
        guard player == nil else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.mixWithOthers])
        try? session.setActive(true)
        player = try? AVAudioPlayer(data: Self.silentWAV())
        player?.numberOfLoops = -1
        player?.play()
        // Calls and alarms interrupt audio; resume afterwards.
        observer = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if raw == AVAudioSession.InterruptionType.ended.rawValue {
                try? AVAudioSession.sharedInstance().setActive(true)
                self?.player?.play()
            }
        }
    }

    func stop() {
        guard player != nil else { return }
        if let observer = observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        player?.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// One second of 8 kHz, 16-bit mono silence.
    private static func silentWAV() -> Data {
        let rate: UInt32 = 8000
        let bytes = rate * 2
        var d = Data()
        func text(_ s: String) { d.append(contentsOf: s.utf8) }
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        text("RIFF"); u32(36 + bytes); text("WAVE")
        text("fmt "); u32(16); u16(1); u16(1); u32(rate); u32(rate * 2); u16(2); u16(16)
        text("data"); u32(bytes)
        d.append(Data(count: Int(bytes)))
        return d
    }
}
