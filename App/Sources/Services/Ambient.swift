import AVFoundation

/// 集中の音。雨・波・焚き火をその場で合成する。ロック中も流れる。
@MainActor
final class Ambient {
    enum Kind: String { case none, rain, sea, fire }

    private var engine: AVAudioEngine?
    private var stopper: Task<Void, Never>?
    private var playing: Kind = .none
    private var watching = false

    func play(_ k: Kind, for seconds: Double? = nil) {
        stop()
        guard k != .none else { return }
        watch()
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? s.setActive(true)
        let e = AVAudioEngine()
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        let synth = Synth(kind: k)
        let node = AVAudioSourceNode(format: format) { _, _, count, list in
            synth.render(Int(count), UnsafeMutableAudioBufferListPointer(list))
            return noErr
        }
        e.attach(node)
        e.connect(node, to: e.mainMixerNode, format: format)
        e.mainMixerNode.outputVolume = 0.5
        guard (try? e.start()) != nil else { return }
        engine = e
        playing = k
        if let seconds {
            stopper = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1e9))
                if !Task.isCancelled { self?.stop() }
            }
        }
    }

    func stop() {
        stopper?.cancel()
        stopper = nil
        guard engine != nil else { return }
        engine?.stop()
        engine = nil
        playing = .none
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
    }

    /// 電話などで止まったあと、終わったら続きを流す
    private func watch() {
        guard !watching else { return }
        watching = true
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            let ended = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.ended.rawValue
            MainActor.assumeIsolated {
                guard ended, let e = self?.engine else { return }
                try? AVAudioSession.sharedInstance().setActive(true)
                try? e.start()
            }
        }
    }

    /// 音の計算は音声用のスレッドで動くので、画面の状態には触れない
    private final class Synth: @unchecked Sendable {
        let kind: Kind
        private var seed: UInt64 = 0x9E3779B97F4A7C15
        private var low: Float = 0, brown: Float = 0, crack: Float = 0, gain: Float = 0, t: Float = 0

        init(kind: Kind) { self.kind = kind }

        private func noise() -> Float {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            return Float(seed >> 40) / Float(1 << 23) - 1
        }

        func render(_ n: Int, _ list: UnsafeMutableAudioBufferListPointer) {
            for i in 0..<n {
                let w = noise()
                var v: Float
                switch kind {
                case .rain:
                    low += (w - low) * 0.35
                    v = low * 0.45 + (abs(noise()) < 0.0009 ? w * 0.6 : 0)
                case .sea:
                    brown = (brown + 0.02 * w) / 1.02
                    t += 1 / 44100
                    if t > 9 { t -= 9 }
                    v = brown * 3.0 * (0.3 + 0.7 * pow(0.5 - 0.5 * cos(t / 9 * 2 * .pi), 1.6))
                case .fire:
                    brown = (brown + 0.02 * w) / 1.02
                    if abs(noise()) < 0.00022 { crack = 1 }
                    crack *= 0.985
                    v = brown * 1.3 + crack * w * 0.7
                case .none: v = 0
                }
                gain = min(1, gain + 1 / 66150) // 1.5秒かけて大きくする
                v *= gain
                for b in list { b.mData?.assumingMemoryBound(to: Float.self)[i] = v }
            }
        }
    }
}
