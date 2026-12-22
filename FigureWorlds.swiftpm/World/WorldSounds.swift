import AVFoundation
import UIKit

/// Soft sounds for things in the world (bell, splash, door click...). They are made in code
/// when the app starts, except the splash and the duck, which are sound files
/// (world_splash.m4a, world_quack.m4a). They only play after a tap, and the speaker button
/// turns them off together with the Figure Shelf action sounds.
///
/// Forest Pond, Dino Valley and Sunny Beach also have a very quiet background sound
/// (amb_<place>.m4a, a seamless 20 s loop) that fades in slowly, and so does rain (amb_rain.m4a). The speaker button and the silent switch stop it.
final class WorldSounds {
    static let shared = WorldSounds()

    enum Sound: CaseIterable {
        case ding, splash, boing, click, whoosh, thud, quack, ribbit, beep
    }

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Sound: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    private init() {
        _ = SoundBoard.shared   // sets up the calm "ambient" audio session
        for _ in 0..<4 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            players.append(node)
        }
        for sound in Sound.allCases {
            buffers[sound] = Self.load(sound, format: format) ?? Self.make(sound, format: format)
        }
        try? engine.start()
        let center = NotificationCenter.default
        center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            self?.ambience?.pause()
        }
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.updateAmbience()
        }
    }

    // MARK: - Background sound of the place

    /// The place he is in. Changing it fades the old background sound out and the new one in.
    var place: SceneKind? {
        didSet { if place != oldValue { updateAmbience() } }
    }
    /// Soft rain is heard instead of the place's own background sound.
    var raining = false {
        didSet { if raining != oldValue { updateAmbience() } }
    }
    private var ambience: AVAudioPlayer?
    private var ambienceName: String?

    /// Matches the background sound to the place and the speaker button.
    func updateAmbience() {
        let name = raining ? "amb_rain" : place.map { "amb_" + $0.rawValue }
        if ambienceName != name || !SoundBoard.shared.enabled, let old = ambience {
            ambience = nil
            ambienceName = nil
            old.setVolume(0, fadeDuration: 0.6)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) { old.stop() }
        }
        guard SoundBoard.shared.enabled, let name else { return }
        if let ambience {
            if !ambience.isPlaying { ambience.play() }   // back from the background
            return
        }
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }   // most places are silent
        player.numberOfLoops = -1
        player.volume = 0
        player.play()
        player.setVolume(0.8, fadeDuration: 2.5)
        ambience = player
        ambienceName = name
    }

    func play(_ sound: Sound, volume: Float = 0.7) {
        guard SoundBoard.shared.enabled, let buffer = buffers[sound] else { return }
        if !engine.isRunning { try? engine.start() }
        guard engine.isRunning else { return }
        let node = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        node.volume = volume
        node.scheduleBuffer(buffer, at: nil, options: .interrupts)
        node.play()
    }

    // MARK: - The musical garden

    private var notePlayers: [AVAudioPlayerNode] = []
    private var nextNote = 0
    private var notes: [Int: AVAudioPCMBuffer] = [:]
    /// C D E G A and on: any of these sound nice together.
    private static let scale: [Double] = [261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 587.33, 659.26, 783.99, 880.00, 1046.5]

    /// One soft note: stones sound like a marimba, flowers like a small bell.
    func note(_ index: Int, bell: Bool) {
        guard SoundBoard.shared.enabled else { return }
        let i = min(max(index, 0), Self.scale.count - 1)
        let key = bell ? i + 100 : i
        if notes[key] == nil {
            let f = Self.scale[i], twoPi = 2 * Double.pi
            notes[key] = Self.render(bell ? 2.2 : 1.2, format) { t in
                let attack = min(1, t / 0.006)
                let end = min(1, max(0, (bell ? 2.2 : 1.2) - t) / 0.1)
                if bell {
                    return 0.17 * attack * end * (exp(-t * 2.2) * sin(twoPi * f * t) + 0.3 * exp(-t * 4) * sin(twoPi * f * 2 * t)
                        + 0.1 * exp(-t * 6) * sin(twoPi * f * 3.01 * t))
                }
                return 0.26 * attack * end * (exp(-t * 4.5) * sin(twoPi * f * t) + 0.18 * exp(-t * 14) * sin(twoPi * f * 3.98 * t))
            }
        }
        guard let buffer = notes[key] else { return }
        if notePlayers.isEmpty {
            // Their own players, so one note rings on while the next one starts.
            for _ in 0..<6 {
                let node = AVAudioPlayerNode()
                engine.attach(node)
                engine.connect(node, to: engine.mainMixerNode, format: format)
                notePlayers.append(node)
            }
        }
        if !engine.isRunning { try? engine.start() }
        guard engine.isRunning else { return }
        let node = notePlayers[nextNote]
        nextNote = (nextNote + 1) % notePlayers.count
        node.volume = 0.8
        node.scheduleBuffer(buffer, at: nil, options: .interrupts)
        node.play()
    }

    /// One of the action sound files, played quietly (the car starting).
    private var filePlayer: AVAudioPlayer?
    func file(_ name: String, volume: Float) {
        guard SoundBoard.shared.enabled, let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        filePlayer?.setVolume(0, fadeDuration: 0.2)
        player.volume = 0
        player.play()
        player.setVolume(volume, fadeDuration: 0.3)
        filePlayer = player
    }

    // MARK: - Making the sounds

    /// A sound that comes from a mono 44.1 kHz file; nil for the ones made in code.
    private static func load(_ sound: Sound, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let name: String
        switch sound {
        case .splash: name = "world_splash"
        case .quack: name = "world_quack"
        default: return nil
        }
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let file = try? AVAudioFile(forReading: url), file.processingFormat == format,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil else { return nil }
        return buffer
    }

    private static func make(_ sound: Sound, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var seed: UInt32 = 12345
        var low: Double = 0
        func noise() -> Double {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Double(seed >> 8) / Double(1 << 23) - 1
        }
        let twoPi = 2 * Double.pi

        switch sound {
        case .ding:
            return render(1.4, format) { t in
                let env = exp(-t * 3.2) * min(1, t / 0.004)
                let tone = sin(twoPi * 1046 * t) + 0.4 * sin(twoPi * 2093 * t) + 0.15 * sin(twoPi * 3136 * t)
                return 0.22 * env * tone
            }
        case .splash:
            return render(0.7, format) { t in
                low += (noise() - low) * 0.18
                let env = min(1, t / 0.01) * exp(-t * 5.5)
                return 0.5 * env * low
            }
        case .boing:
            return render(0.5, format) { t in
                let f = 220 + 300 * (1 - exp(-t * 9)) + 18 * sin(twoPi * 9 * t)
                let env = min(1, t / 0.005) * exp(-t * 5)
                return 0.28 * env * sin(twoPi * f * t)
            }
        case .click:
            return render(0.08, format) { t in
                let env = min(1, t / 0.002) * exp(-t * 70)
                return 0.3 * env * sin(twoPi * 1800 * t)
            }
        case .whoosh:
            return render(0.8, format) { t in
                low += (noise() - low) * 0.06
                let env = sin(Double.pi * min(1, t / 0.8))
                return 0.6 * env * env * low
            }
        case .quack:
            return render(0.32, format) { t in
                // A soft nasal "quack": a buzzy tone that bends down.
                let f = 520 - 260 * t
                let saw = (t * f).truncatingRemainder(dividingBy: 1) * 2 - 1
                let env = min(1, t / 0.01) * exp(-t * 7)
                return 0.16 * env * (saw * 0.6 + sin(twoPi * f * 2 * t) * 0.4)
            }
        case .ribbit:
            return render(0.36, format) { t in
                // Two quick low croaks.
                let gate: Double = (t < 0.12 || (t > 0.18 && t < 0.3)) ? 1 : 0
                let pulse = sin(twoPi * 32 * t) > 0 ? 1.0 : 0.3
                return 0.22 * gate * pulse * sin(twoPi * (180 + 40 * sin(twoPi * 4 * t)) * t)
            }
        case .thud:
            return render(0.25, format) { t in
                let env = min(1, t / 0.003) * exp(-t * 18)
                return 0.45 * env * sin(twoPi * (95 - 30 * t) * t)
            }
        case .beep:
            return render(0.42, format) { t in
                // A soft robot "boo-bip": two gentle tones.
                let first = t < 0.16
                let local = first ? t : t - 0.2
                guard local >= 0 else { return 0 }
                let env = min(1, local / 0.01) * exp(-local * 9)
                let f: Double = first ? 523 : 784
                return 0.18 * env * sin(twoPi * f * local)
            }
        }
    }

    private static func render(_ seconds: Double, _ format: AVAudioFormat, _ sample: (Double) -> Double) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let frames = AVAudioFrameCount(seconds * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let data = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        for i in 0..<Int(frames) {
            data[i] = Float(sample(Double(i) / rate))
        }
        return buffer
    }
}
