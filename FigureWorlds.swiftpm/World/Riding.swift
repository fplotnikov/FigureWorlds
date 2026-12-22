import RealityKit
import Foundation

/// Driving the car, the train, the boat and the big dinosaur; the musical garden, the puddles,
/// and the things on the beach.
extension WorldCoordinator {
    // MARK: - Riding

    func startRiding(_ m: Mount) {
        finishMoves()
        myTarget = nil
        m.stop()
        m.setParked(false, in: village)
        switch m.style {
        case .car: WorldSounds.shared.file(m.id == "buggy" ? "sfx_run_rover" : "sfx_run_car", volume: 0.3)
        case .train: WorldSounds.shared.file("sfx_run_train", volume: 0.3)
        case .boat: WorldSounds.shared.file("sfx_run_boat", volume: 0.3)
        case .dino: WorldSounds.shared.file("sfx_dino_wave", volume: 0.3)
        }
    }

    /// A tap while he rides.
    func steer(_ m: Mount, _ tap: Tap) {
        switch tap {
        case .me:
            getOff()
        case .use(let thing) where thing === m.thing:
            getOff()
        case .use(let thing) where thing.fromAfar:
            use(thing)
        case .use:
            getOff { [weak self] in self?.perform(tap) }
        case .friend(let f):
            f.walker.rig.quiet = false
            if !f.walker.isBusy { f.walker.playAction(.wave) }
            me.playAction(.wave)
        case .ground(let p, _):
            drive(m, to: p)
        case .pad(let pad):
            drive(m, to: pad.center)
        case .prop(let prop):
            drive(m, to: flat(prop.entity.position(relativeTo: nil)))
        }
    }

    func drive(_ m: Mount, to p: SIMD2<Float>) {
        SoundBoard.shared.ui(.step, volume: 0.25)
        if m.style == .boat {
            if p.y > -0.9 {
                // The land: sail to the shore, hop off and walk there.
                m.go(to: village.keepOnWater(p), via: []) { [weak self] in
                    guard let self, self.me.ride?.thing === m.thing else { return }
                    self.getOff { [weak self] in self?.perform(.ground(p, 0)) }
                }
            } else {
                m.go(to: village.keepOnWater(p), via: [])
            }
            return
        }
        let wide = Village.wideLevel
        var goal = village.clampToWorld(p)
        if !village.isFree(goal, level: wide) {
            guard let i = village.nearestFreeCell(goal, level: wide, maxRing: 30) else { return }
            goal = village.navCenter(i)
        }
        m.go(to: goal, via: Array(village.findPath(from: m.position, to: goal, level: wide).dropLast()))
    }

    /// He has let go of the seat; the vehicle waits here and everyone hops down.
    func climbOff(_ m: Mount, then next: (@MainActor () -> Void)?) {
        m.stop()
        m.setParked(true, in: village)
        stepDown(me, from: m, then: next)
    }

    /// Hops down to a free spot beside it. Out on the sea: a splash, and a slow sink to the sand.
    func stepDown(_ w: Walker, from m: Mount, then next: (@MainActor () -> Void)? = nil) {
        let others = ([me] + friends.map { $0.walker }).filter { $0 !== w && !$0.isRiding }
        let seat = w.ground
        func clear(_ p: SIMD2<Float>) -> Bool {
            village.isFree(p, level: 0) && !others.contains { simd_distance($0.landing ?? $0.ground, p) < 0.9 }
        }
        var spot: SIMD2<Float>?
        if m.style == .boat, m.position.y > -3.2 {
            // Near the shore: onto the sand.
            for x: Float in [0, 0.95, -0.95, 1.9, -1.9] where spot == nil {
                let p = SIMD2<Float>(seat.x + x, -0.45)
                if clear(p) { spot = p }
            }
        }
        for reach in [m.radius + 0.6, m.radius + 1.3] where spot == nil {
            for a: Float in [.pi / 2, -.pi / 2, 1.0, -1.0, 2.2, -2.2, .pi, 0] {
                let p = village.clampToWorld(seat + SIMD2<Float>(sin(m.yaw + a), cos(m.yaw + a)) * reach)
                if clear(p) { spot = p; break }
            }
        }
        let p = spot ?? village.nearestFreeCell(seat, level: 0, maxRing: 20).map { village.navCenter($0) } ?? seat
        let floor = village.height(at: p)
        w.level = 0
        guard let water = village.water, floor < water - 0.9 else {
            w.hop(to: [p.x, floor, p.y], yaw: w.yaw, then: next)
            return
        }
        let top = water - 0.5
        w.run([Walker.Key(position: [p.x, top, p.y], yaw: w.yaw, duration: 0.55, hop: 0.5)]) { [weak self, weak w] in
            guard let self, let w else { return }
            if w === self.me { WorldSounds.shared.play(.splash, volume: 0.35) }
            self.sparkle(at: [p.x, water + 0.05, p.y], colors: [0xBFE8FA, 0xFFFFFF, 0x8ED3F5], count: 10, power: 0.55, silent: true)
            w.run([Walker.Key(position: [p.x, floor, p.y], yaw: w.yaw, duration: max(0.8, (top - floor) / 1.7))], then: next)
        }
    }

    // MARK: - The musical garden and the puddles

    func strike(_ pad: NotePad) {
        pad.time = 0
        WorldSounds.shared.note(pad.note, bell: pad.isFlower)
    }

    /// Who steps on a flower or a stone, and who steps in a puddle. Only his steps make a sound.
    func updateSteps(_ dt: Float) {
        for pad in village.pads { pad.update(dt) }
        guard !village.pads.isEmpty || !village.puddles.isEmpty else { return }
        for w in [me] + friends.map({ $0.walker }) {
            let id = ObjectIdentifier(w)
            let driving = w === me && (me.ride?.thing.mount).map { $0.style != .boat } ?? false
            let onGround = w.level == 0 && !w.isBusy && (!w.isRiding || driving)
            for pad in village.pads {
                let d = onGround ? simd_distance(pad.center, w.ground) : 100
                if d < pad.radius * 0.85 {
                    if pad.inside.insert(id).inserted {
                        if w === me { strike(pad) } else { pad.time = 0 }
                    }
                } else if d > pad.radius {
                    pad.inside.remove(id)
                }
            }
            for puddle in village.puddles {
                let d = onGround && puddle.isWet ? simd_distance(puddle.center, w.ground) : 100
                if d < puddle.radius * 0.8 {
                    if puddle.inside.insert(id).inserted {
                        if w === me { WorldSounds.shared.play(.splash, volume: 0.28) }
                        sparkle(at: [w.ground.x, 0.08, w.ground.y], colors: [0xBFE8FA, 0xFFFFFF, 0x8ED3F5], count: 10, power: 0.55, silent: true)
                    }
                } else if d > puddle.radius {
                    puddle.inside.remove(id)
                }
            }
        }
    }

    // MARK: - On the beach

    func useBeachThing(_ t: Interactive) {
        t.time = 0
        switch t.kind {
        case .clam: WorldSounds.shared.play(.ding, volume: 0.25)
        case .bubbles: WorldSounds.shared.play(.whoosh, volume: 0.3)
        case .fish: SoundBoard.shared.ui(.wisp, volume: 0.35)
        case .crab: WorldSounds.shared.play(.click, volume: 0.35)
        case .sandcastle:
            t.value = t.value >= 5 ? 1 : t.value + 1
            WorldSounds.shared.play(.thud, volume: 0.4)
            if t.value == 5 { sparkle(at: [t.center.x, 1.3, t.center.y]) }
        default: break
        }
    }

    func updateBeachThing(_ t: Interactive, _ dt: Float) {
        switch t.kind {
        case .clam:
            t.value = ease(t.value, t.time < 5 ? 0.95 : 0.1, dt * 2)
            t.parts["lid"]?.orientation = rotX(-t.value)
        case .bubbles:
            // A few all the time; many after a tap.
            t.value = ease(t.value, t.time < 5 ? 1 : 0, dt * 1.5)
            let height = (village.water ?? 0) - t.floatY - 0.5
            for i in 0..<16 {
                guard let b = t.parts["bubble\(i)"] else { continue }
                let size: Float = i % 5 == 0 ? 1 : t.value
                let on = size > 0.03
                if b.isEnabled != on { b.isEnabled = on }
                guard on else { continue }
                let k = Float(i)
                let u = (clock * 0.22 + k * 0.381).truncatingRemainder(dividingBy: 1)
                b.position = [t.center.x + 0.16 * sin(clock * 1.6 + k * 2) * (0.4 + u), t.floatY + 0.25 + u * height,
                              t.center.y + 0.16 * cos(clock * 1.4 + k * 1.3) * (0.4 + u)]
                b.scale = SIMD3<Float>(repeating: size * min(1, u * 8) * (0.55 + 0.7 * u) * (1 + 0.3 * sin(k)))
            }
        case .fish:
            t.value = ease(t.value, t.time < 3 ? 1 : 0, dt * 2)
            t.phase += dt * (0.55 + 1.7 * t.value) / t.ringRadius
            for i in 0..<6 {
                guard let f = t.parts["fish\(i)"] else { continue }
                let k = Float(i)
                let a = t.phase - k * 0.42 / t.ringRadius
                let r = t.ringRadius + 0.22 * sin(k * 2.4)
                f.position = [t.center.x + r * sin(a), t.floatY + 0.2 * sin(k * 1.9 + clock * 0.7), t.center.y + r * cos(a)]
                f.orientation = rotY(a + .pi / 2)
                t.parts["tail\(i)"]?.orientation = rotY(0.45 * sin(clock * (7 + 6 * t.value) + k))
            }
        case .crab:
            t.value = ease(t.value, t.time < 1.6 ? 1 : 0, dt * 5)
            let x = 0.7 * sin(clock * 0.3 + t.phase) + 0.45 * t.value * sin(t.time * 7)
            let hop = 0.12 * t.value * abs(sin(t.time * 7))
            t.parts["crab"]?.position = [t.center.x + x, hop, t.center.y]
        case .sandcastle:
            for i in 0..<5 {
                guard let tower = t.parts["tower\(i)"] else { continue }
                let want: Float = Float(i) < t.value ? 1 : 0.01
                let s = ease(tower.scale.x, want, dt * 5)
                tower.scale = SIMD3<Float>(repeating: s)
                let on = s > 0.03
                if tower.isEnabled != on { tower.isEnabled = on }
            }
        default:
            break
        }
    }
}
