import AVFoundation
import UIKit

/// Soft, original action sounds (Resources/Sounds, made by models/make_sounds.py).
/// Sounds only ever start from a tap: an action, "Again" repeating that action, or picking
/// an animal, colour or extra. Uses the ambient category, so the silent switch mutes them
/// and other audio keeps playing. The speaker button turns them off (remembered).
final class SoundBoard {
    static let shared = SoundBoard()
    static let storageKey = "figureShelf.sound"

    private var players: [String: AVAudioPlayer] = [:]
    private var current: AVAudioPlayer?
    /// Figure Worlds: the figure whose move started `current` (his, or the friend's).
    private weak var owner: AnyObject?

    /// Figure Worlds: the place the animal is in. Dancing plays that place's own little tune
    /// (sfx_dance_<place>.m4a, made by tools/make_dance_music.py).
    var danceTheme: String?

    var enabled: Bool {
        UserDefaults.standard.object(forKey: Self.storageKey) as? Bool ?? true
    }

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let vehicles = ["car", "truck", "bike", "snow", "digger", "jet", "plane", "heli", "boat",
                        "train", "sub", "tractor", "bus", "forklift", "cable", "rover", "airship"].map { "run_" + $0 }
        let servos = ["dance", "jump", "run", "spin"].map { "anim_" + $0 }
        let dinos = ["dance", "jump", "run", "fly"].map { "dino_" + $0 }
        let places = ["village", "pond", "snow", "workshop", "carnival", "prehistoric"].map { "dance_" + $0 } + ["jump_moon"]   // Figure Worlds
        let seas = ["jump", "run"].map { "sea_" + $0 }            // Figure Shelf models/new10dino/make_sea_sounds.py
        for name in ["dance", "jump", "run", "spin", "pop"] + vehicles + servos + dinos + places + seas {
            guard let url = Bundle.main.url(forResource: "sfx_" + name, withExtension: "m4a"),
                  let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.prepareToPlay()
            players[name] = player
        }
    }

    /// Starts the sound for an action from the beginning (nil just fades out what plays).
    /// `repeating`: "Again" is repeating the move, so a long dance tune keeps going.
    /// `vehicle`: robots run as a vehicle, with its own soft engine sound.
    /// `animatronic`: servo clicks (and a calliope for dance) instead of the soft sounds.
    /// `dinosaur`: a soft "rawr" for dance, padded footsteps for run;
    /// `flyer` (Pteranodon) whooshes its wings on run instead; `swimmer` (the sea reptiles and
    /// Megalodon) gets gentle water swishes and splashes instead of the rawr and footsteps.
    func play(_ action: FigureAction?, vehicle: String? = nil, animatronic: Bool = false,
              dinosaur: Bool = false, flyer: Bool = false, swimmer: Bool = false,
              repeating: Bool = false, by figure: AnyObject? = nil) {
        guard let action else {
            // The friend finishing a copied dance must not stop the tune he is still dancing to.
            if owner == nil || figure == nil || owner === figure { fadeOutCurrent() }
            return
        }
        guard enabled else { fadeOutCurrent(); return }
        var name = action == .run && vehicle != nil ? "run_" + vehicle!
            : (animatronic ? "anim_" + action.rawValue : action.rawValue)
        if dinosaur {
            name = action == .run && flyer ? "dino_fly" : "dino_" + action.rawValue
            if swimmer, players["sea_" + action.rawValue] != nil { name = "sea_" + action.rawValue }
            if players[name] == nil { name = action.rawValue }   // spin keeps the usual whoosh
        }
        // Figure Worlds: each place has its own dance tune.
        if action == .dance, !animatronic, !dinosaur, let theme = danceTheme, players["dance_" + theme] != nil {
            name = "dance_" + theme
        }
        // On the Moon everyone jumps once, high and slow, so the sound is one long soft "boing".
        if action == .jump, let theme = danceTheme, players["jump_" + theme] != nil { name = "jump_" + theme }
        // Every figure waves the same way: a calm spoken "Hi!", or a soft two-note chime when the
        // spoken names are off. "Again" keeps waving without saying it over and over.
        if action == .wave {
            if repeating { return }
            let hello = speaks ? "hello_hi" : "hello_chime"
            if let player = helloPlayer(hello) {
                if player === current, player.isPlaying { return }   // a friend waving back at the same moment
                hushName()
                name = hello
            }
        }
        guard let player = players[name] else { fadeOutCurrent(); return }
        // "Again": a dance tune longer than the dance (16 s) carries on instead of starting over.
        // Only dances: a robot's vehicle run is also longer than 4 s but must restart with its move.
        let isLong = action == .dance && player.duration > action.duration + 1
        // The friend joining in dances to the tune that is already playing.
        if repeating || owner !== figure, isLong, player === current, player.isPlaying { return }
        fadeOutCurrent()
        player.numberOfLoops = isLong ? -1 : 0
        player.currentTime = 0
        player.volume = 0
        player.play()
        player.setVolume(0.8, fadeDuration: 0.08)
        current = player
        owner = figure
    }

    /// The hello is loaded the first time it is needed.
    private func helloPlayer(_ name: String) -> AVAudioPlayer? {
        if let player = players[name] { return player }
        guard let url = Bundle.main.url(forResource: "sfx_" + name, withExtension: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.prepareToPlay()
        players[name] = player
        return player
    }

    /// A very quiet pop when something is chosen.
    func pop() {
        guard enabled, let player = players["pop"] else { return }
        player.currentTime = 0
        player.volume = 0.35
        player.play()
    }

    /// Gentle interface sounds rendered from Bencho's free (MIT) recipes, see
    /// Resources/Sounds/BENCHO-LICENSE.txt and make_bencho_sounds.py. Only positive, soft sounds:
    /// nothing here means "no" or "wrong".
    enum UISound: String, CaseIterable {
        case plop, wisp, whisk, drape, glide, landed, perk, tick, step, hail, float, latch, drift
    }
    private lazy var uiPlayers: [UISound: AVAudioPlayer] = {
        var all: [UISound: AVAudioPlayer] = [:]
        for sound in UISound.allCases {
            guard let url = Bundle.main.url(forResource: "bencho_" + sound.rawValue, withExtension: "wav"),
                  let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.prepareToPlay()
            all[sound] = player
        }
        return all
    }()

    /// Plays a short interface sound (after a tap) on top of whatever action sound plays.
    func ui(_ sound: UISound, volume: Float = 0.45) {
        guard enabled, let player = uiPlayers[sound] else { return }
        player.currentTime = 0
        player.volume = volume
        player.play()
    }

    // MARK: - Saying a figure's name

    /// Spoken names on or off (on unless turned off): the button in the figure chooser (NamesButton).
    static let namesKey = "figureShelf.names"
    /// Spoken names and the spoken hello: on, and VoiceOver is not already talking.
    private var speaks: Bool {
        (UserDefaults.standard.object(forKey: Self.namesKey) as? Bool ?? true) && !UIAccessibility.isVoiceOverRunning
    }
    private var namePlayer: AVAudioPlayer?
    private var nameTurn = 0

    /// Says the figure's name in a calm voice (Resources/Sounds/name_<figure>.m4a, "Heart" from the
    /// Kokoro voice model). Only after a tap on a figure, just behind the soft plop. A quick next tap
    /// replaces the name, so names never pile up. Quiet when VoiceOver already reads the names.
    func sayName(of animal: Animal) {
        hushName()
        guard enabled, speaks,
              let url = Bundle.main.url(forResource: "name_" + animal.rawValue, withExtension: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.volume = 0.8
        player.prepareToPlay()
        let turn = nameTurn
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self, self.nameTurn == turn, self.enabled else { return }
            self.namePlayer = player
            player.play()
        }
    }

    /// Fades out a name that is being said and drops one that is about to start.
    func hushName() {
        nameTurn += 1
        guard let old = namePlayer else { return }
        namePlayer = nil
        old.setVolume(0, fadeDuration: 0.1)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { old.stop() }
    }

    /// Called when the speaker button turns sounds off.
    func stopAll() {
        fadeOutCurrent()
        hushName()
    }

    private func fadeOutCurrent() {
        guard let old = current else { return }
        current = nil
        old.setVolume(0, fadeDuration: 0.15)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.17) { [weak self] in
            if self?.current !== old { old.stop() }
        }
    }
}
