import AVFoundation
import UIKit

/// 手応えの音（その場で作る短い音。外の音源は使わない）と振動。
/// 音量の段階：もどす 0.35・ひたす 0.5・広がる 0.4〜0.6・重ね染め 0.55・媒染 0.5・染め上がり 0.8
@MainActor
final class Feel {
    static let shared = Feel()

    enum Sound: CaseIterable {
        /// 壺に布をひたす（ぽとん）
        case drip
        /// 染みが広がる（しゅわ）。広がったマスが多いほど長く
        case seep
        /// 重ね染め（低いとぷん）
        case deepen
        /// 媒染（鉄の甕を打つ、きん）
        case mordant
        /// 選べない（こつ・低い）
        case miss
        /// 染め上がり（風鈴のような 4 音）
        case done
        /// 布が乾いた（下がる 2 音）
        case dried
        /// もどす（布をめくる）
        case undo
    }

    var soundOn = true
    var hapticsOn = true
    /// 撮影・UI テストでは鳴らさない
    var allowed = true

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Sound: AVAudioPCMBuffer] = [:]
    private var next = 0
    private var started = false
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)

    private init() {}

    private func start() {
        guard !started, let format else { return }
        started = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        for _ in 0..<5 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        for s in Sound.allCases { buffers[s] = Self.make(s, format: format) }
        try? engine.start()
    }

    /// pitch：連続の数で音を上げる（1.0 が基本）
    func play(_ sound: Sound, volume: Float = 0.5, pitch: Float = 1) {
        guard allowed, soundOn else { return }
        start()
        guard engine.isRunning, let buffer = buffers[sound], !players.isEmpty else { return }
        let p = players[next % players.count]
        next += 1
        p.volume = volume
        p.scheduleBuffer(pitch == 1 ? buffer : (Self.shifted(buffer, by: pitch) ?? buffer), at: nil, options: .interrupts)
        if !p.isPlaying { p.play() }
    }

    func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat = 1) {
        guard allowed, hapticsOn else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: max(0.2, min(1, intensity)))
    }

    func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard allowed, hapticsOn else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }

    func select() {
        guard allowed, hapticsOn else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// 音の高さを変えた写し（間引き・補間。短い音なので軽い）
    private static func shifted(_ src: AVAudioPCMBuffer, by factor: Float) -> AVAudioPCMBuffer? {
        guard let input = src.floatChannelData?[0] else { return nil }
        let n = Int(Float(src.frameLength) / factor)
        guard n > 0, let out = AVAudioPCMBuffer(pcmFormat: src.format, frameCapacity: AVAudioFrameCount(n)),
              let data = out.floatChannelData?[0] else { return nil }
        out.frameLength = AVAudioFrameCount(n)
        let last = Int(src.frameLength) - 1
        for i in 0..<n {
            let pos = Float(i) * factor
            let a = min(last, Int(pos))
            let b = min(last, a + 1)
            let t = pos - Float(a)
            data[i] = input[a] * (1 - t) + input[b] * t
        }
        return out
    }

    private static func make(_ s: Sound, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let length: Double = switch s {
        case .drip: 0.18
        case .seep: 0.45
        case .deepen: 0.4
        case .mordant: 0.9
        case .miss: 0.14
        case .done: 1.4
        case .dried: 0.7
        case .undo: 0.16
        }
        let frames = AVAudioFrameCount(rate * length)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let data = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frames
        var seed: UInt32 = 27_182
        func noise() -> Float {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Float(seed >> 8) / Float(1 << 24) * 2 - 1
        }
        var low: Float = 0
        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            let u = t / length
            var v: Float = 0
            switch s {
            case .drip:
                // 水面に落ちる：上がっていく短い音
                let f = 520 + 900 * u
                v = Float(sin(2 * .pi * f * t) * exp(-t * 26)) * 0.55
            case .seep:
                // 布にしみ込む：やわらかい雑音が広がって消える
                low += (noise() - low) * Float(0.06 + 0.1 * (1 - u))
                v = low * Float(sin(u * .pi)) * 1.6
            case .deepen:
                // 甕の底で泡がはじける低い音
                let env = exp(-t * 7)
                v = Float((sin(2 * .pi * 150 * t) + 0.5 * sin(2 * .pi * 310 * t)) * env) * 0.5
                if i % 2_600 < 60 { v += noise() * 0.25 * Float(1 - u) }
            case .mordant:
                // 鉄の甕：倍音の多い金属の音
                let env = exp(-t * 4.5)
                v = Float((sin(2 * .pi * 880 * t) * 0.5 + sin(2 * .pi * 1_243 * t) * 0.3 + sin(2 * .pi * 2_100 * t) * 0.15) * env) * 0.55
            case .miss:
                let env = exp(-t * 30)
                v = Float(sin(2 * .pi * 180 * t) * env) * 0.6
            case .done:
                // 風鈴：ミ・ソ・ド・ミ（高め）
                let notes: [Double] = [659.25, 783.99, 1_046.5, 1_318.5]
                let idx = min(3, Int(t / 0.17))
                let lt = t - Double(idx) * 0.17
                let f = notes[idx]
                let env = exp(-lt * (idx == 3 ? 2.4 : 6))
                v = Float((sin(2 * .pi * f * lt) + 0.35 * sin(2 * .pi * f * 2.4 * lt)) * env) * 0.3
            case .dried:
                let f = t < 0.3 ? 392.0 : 293.66
                let lt = t < 0.3 ? t : t - 0.3
                v = Float(sin(2 * .pi * f * lt) * exp(-lt * 6)) * 0.35
            case .undo:
                low += (noise() - low) * Float(0.15 + 0.5 * u)
                v = low * Float(sin(u * .pi)) * 0.9
            }
            data[i] = max(-1, min(1, v))
        }
        return buf
    }
}
