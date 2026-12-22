import RealityKit
import Foundation

/// One of the friends he invited: follows him about, copies his dances, rides along and
/// uses the swings. Friends never block him and never need anything.
@MainActor
final class Friend {
    /// Which of the four places in the row of friends.
    let slot: Int
    let walker: Walker
    var look: Look
    var idle: Float = 0
    var nextWander: Float
    /// Seconds until it may plan another walk.
    var cooldown: Float = 0
    /// What it is about to do because he does it.
    var copy: (action: FigureAction, delay: Float)?
    /// Dancing along: it goes on for as long as he does ("Again").
    var copying = false
    /// Sparkles once the chooser is closed (just invited, or dressed up).
    var sparkle = false
    /// Just invited: waves hello.
    var hello = false
    /// The seat it is walking or hopping to.
    var heading: Interactive?
    var headingSeat: Entity?
    /// Seconds left on the swing, and until it wants to play again.
    var playLeft: Float = 0
    var playPause: Float
    /// Where it is walking to, so two friends don't choose the same spot.
    var spot: SIMD2<Float>?

    init(slot: Int, look: Look, at p: SIMD2<Float>, yaw: Float) {
        self.slot = slot
        self.look = look
        walker = Walker(look: look, at: p, yaw: yaw)
        walker.walkSpeed = 2.4
        nextWander = 3 + Float(slot)
        playPause = 9 + Float(slot) * 5
    }

    func reset(at p: SIMD2<Float>, yaw: Float) {
        walker.reset(at: p, yaw: yaw)
        idle = 0
        cooldown = 0
        copy = nil
        heading = nil
        headingSeat = nil
        spot = nil
        playPause = 9 + Float(slot) * 5
    }
}

extension WorldCoordinator {
    /// A free spot near him for a friend to appear.
    func friendStart(_ i: Int) -> SIMD2<Float> {
        let angles: [Float] = [1.1, -1.1, 1.9, -1.9, 2.6, -2.6, .pi, 0.5, -0.5, 0]
        for reach in [Float(1.6), 2.4] {
            for k in angles.indices {
                let a = me.yaw + angles[(k + i) % angles.count]
                let p = village.clampToWorld(me.ground + SIMD2<Float>(sin(a), cos(a)) * reach)
                if village.isFree(p, level: me.level), !friends.contains(where: { simd_distance($0.walker.ground, p) < 0.95 }) { return p }
            }
        }
        return me.ground + SIMD2<Float>(1.4, 0.7)
    }

    /// Someone was invited, said goodbye, or got a new look.
    func applyFriends(_ looks: [Int: Look]) {
        for f in friends where looks[f.slot] == nil {
            let at = f.walker.entity.position(relativeTo: nil) + SIMD3<Float>(0, 0.45, 0)
            let thing = f.walker.leaveRide()?.thing
            f.walker.entity.removeFromParent()
            friends.removeAll { $0 === f }
            if let thing { thing.isOn = hasRiders(thing) }
            sparkle(at: at, silent: true)
        }
        for (slot, look) in looks.sorted(by: { $0.key < $1.key }) {
            if let f = friends.first(where: { $0.slot == slot }) {
                if f.look != look {
                    f.look = look
                    f.walker.rig.setLook(look)
                    f.sparkle = true
                }
            } else {
                let p = friendStart(friends.count)
                let f = Friend(slot: slot, look: look, at: p, yaw: yawFacing(from: p, to: me.ground))
                if me.level == 1 { f.walker.level = 1 }
                f.sparkle = true
                f.hello = true
                world?.addChild(f.walker.entity)
                friends.append(f)
            }
        }
    }

    func hasRiders(_ thing: Interactive) -> Bool {
        me.ride?.thing === thing || friends.contains { $0.walker.ride?.thing === thing }
    }

    /// What a friend keeps away from: him, the other friends, and whatever he is driving.
    func keepClear(of f: Friend) -> [(at: SIMD2<Float>, apart: Float)] {
        var list: [(at: SIMD2<Float>, apart: Float)] = []
        if me.level == f.walker.level {
            if let m = me.ride?.thing.mount {
                if m.style != .boat, f.heading !== m.thing {
                    list.append((m.position, m.radius + 0.35))
                    for w in m.wagons { list.append((flat(w.entity.position), m.radius + 0.25)) }
                }
            } else if !me.isRiding, !me.isBusy {
                list.append((me.ground, 0.68))
            }
        }
        for o in friends where o !== f && o.walker.level == f.walker.level && !o.walker.isRiding && !o.walker.isBusy {
            list.append((o.walker.ground, 0.5))
        }
        return list
    }

    // MARK: - Dancing along

    /// The friends near him do what he does, one after the other.
    func friendsCopy(_ action: FigureAction) {
        var delay: Float = 0.35
        for f in friends where f.walker.level == me.level && simd_distance(f.walker.ground, me.ground) < 8 {
            f.copy = (action: action, delay: delay)
            delay += 0.25
        }
    }

    /// The friends join in when something fun starts nearby (the TV).
    func friendsJoin(_ action: FigureAction, near thing: Interactive) {
        var delay: Float = 0.8
        for f in friends where f.walker.level == thing.level && !f.walker.isBusy && !f.walker.isRiding
            && simd_distance(f.walker.ground, thing.center) < 7 {
            f.copy = (action: action, delay: delay)
            delay += 0.3
        }
    }

    // MARK: - Every frame

    func updateFriend(_ f: Friend, _ dt: Float) {
        let w = f.walker
        f.cooldown -= dt
        f.playPause -= dt
        w.rig.keepGoing = f.copying && me.rig.isActing && me.rig.keepGoing
        if f.copying && !w.rig.isActing { f.copying = false }

        if f.hello, !f.sparkle, !w.isBusy {
            f.hello = false
            w.rig.quiet = false
            w.face(yawFacing(from: w.ground, to: me.ground))
            w.playAction(.wave)
            f.idle = -2
        }
        if let copy = f.copy {
            f.copy = (action: copy.action, delay: copy.delay - dt)
            if copy.delay - dt <= 0, !w.isBusy {
                f.copy = nil
                w.rig.quiet = true   // they share the tune he started
                if !w.isRiding {
                    f.heading = nil
                    w.face(yawFacing(from: w.ground, to: me.ground))
                }
                w.playAction(copy.action)
                f.copying = true
                f.idle = -Float(copy.action.duration)
            }
        }
        if w.isBusy { return }

        // Riding along with him, or on a swing.
        if let ride = w.ride {
            if ride.thing.mount != nil {
                if me.ride?.thing !== ride.thing && !(me.isBusy && myTarget === ride.thing) { friendGetsOff(f) }
                return
            }
            f.playLeft -= dt
            let together = me.ride?.thing.mount == nil && me.isRiding
            let far = simd_distance(w.ground, me.ground) > 9 || me.level != w.level
            if far || (f.playLeft <= 0 && !together) { friendGetsOff(f) }
            return
        }
        if w.rig.isActing { return }

        if let mount = me.ride?.thing.mount, !me.isBusy {
            if f.heading !== mount.thing || f.headingSeat == nil { f.headingSeat = freeSeat(on: mount, for: f) }
            if let seat = f.headingSeat {
                board(f, mount, seat)
                return
            }
            if mount.style == .boat {   // no seat left: it plays on the beach until he is back
                f.heading = nil
                return
            }
        }
        if let h = f.heading {
            if h.mount != nil || !w.isWalking {   // he got off again, or the walk ended somewhere else
                f.heading = nil
                f.headingSeat = nil
                w.stop()
            } else { return }
        }

        let sameFloor = w.level == me.level
        let distance = sameFloor ? simd_distance(w.ground, me.ground) : 100
        if distance < 9, f.playPause <= 0, !w.isWalking, !me.isWalking || me.isRiding, wantsToPlay(f) { return }
        if distance > 3.4 && f.cooldown <= 0 {
            guard !me.isBusy, !w.isWalking || me.ride?.thing.mount != nil else { return }
            w.walkSpeed = me.ride?.thing.mount != nil ? 3.4 : (distance > 6 ? 3 : 2.4)
            var dir = w.ground - me.ground
            let len = simd_length(dir)
            dir = (len < 0.01 || !sameFloor) ? SIMD2<Float>(0.8, -0.6) : dir / len
            // Next to him, but not where it hides him from the camera or stands in a tree.
            let reach: Float = me.ride?.thing.mount.map { $0.radius + 1.4 } ?? 1.6
            var target = village.clampToWorld(me.ground + dir * reach)
            for k in 1..<12 {
                if friendSpotOK(target, for: f, level: me.level) { break }
                let a = Float((k + 1) / 2) * 0.55 * (k % 2 == 0 ? -1 : 1)
                target = village.clampToWorld(me.ground + rotateY(dir, a) * reach)
            }
            f.cooldown = 1.0   // don't plan a new walk every frame if this one can't start
            friendWalks(f, to: target, level: me.level)
        } else if !w.isWalking {
            f.idle += dt
            // Standing between the camera and him: move out of the way soon.
            if sameFloor && f.idle > 0.8 && f.idle < f.nextWander && inCameraCorridor(w.ground) {
                f.idle = f.nextWander + 0.01
            }
            if f.idle > f.nextWander {
                f.idle = 0
                f.nextWander = Float.random(in: 4...9)
                for _ in 0..<10 {
                    let a = Float.random(in: 0..<(2 * .pi))
                    let p = village.clampToWorld(me.ground + SIMD2<Float>(sin(a), cos(a)) * Float.random(in: 1.6...3))
                    if friendSpotOK(p, for: f, level: w.level) {
                        w.walkSpeed = 1.3
                        friendWalks(f, to: p, level: w.level)
                        return
                    }
                }
            }
        }
    }

    private func friendWalks(_ f: Friend, to p: SIMD2<Float>, level: Int) {
        f.spot = p
        travel(f.walker, to: p, level: level) { [weak self, weak f] in
            guard let self, let f else { return }
            f.spot = nil
            if f.walker.arrivedStuck { f.cooldown = 2.5 }
            f.walker.face(yawFacing(from: f.walker.ground, to: self.me.ground))
        }
    }

    /// A good place for a friend to stand: free ground, not touching him or another friend, not
    /// blocking the view.
    func friendSpotOK(_ p: SIMD2<Float>, for f: Friend, level: Int) -> Bool {
        village.isFree(p, level: level)
            && simd_distance(p, me.ground) > 1.3
            && !(level == me.level && inCameraCorridor(p))
            && !friends.contains { $0 !== f && simd_distance($0.spot ?? $0.walker.ground, p) < 0.95 }
    }

    // MARK: - Swings, benches and the carousel

    /// Finds a free swing, bench or carousel horse nearby and goes there. True when it found one.
    private func wantsToPlay(_ f: Friend) -> Bool {
        // When he is on a swing they come soon; by themselves only now and then.
        let withHim = me.isRiding && me.ride?.thing.mount == nil
        f.playPause = withHim ? 1.5 : Float.random(in: 14...26)
        let level = f.walker.level
        var options: [(thing: Interactive, seat: Entity, d: Float)] = []
        for t in village.interactives where t.level == level && t !== myTarget && [.swing, .bench, .merry].contains(t.kind) {
            let d = simd_distance(t.center, me.ground)
            guard d < 8 else { continue }
            if t.kind == .merry {
                guard withHim, me.ride?.thing === t else { continue }   // it only turns when he wants it to
                let taken = [me.ride?.anchor] + friends.flatMap { [$0.walker.ride?.anchor, $0.headingSeat] }
                let free = (0..<12).compactMap { t.parts["saddle\($0)"] }.filter { s in !taken.contains { $0 === s } }
                let near = free.min { simd_distance(flat($0.position(relativeTo: nil)), f.walker.ground) < simd_distance(flat($1.position(relativeTo: nil)), f.walker.ground) }
                if let near { options.append((t, near, d - 3)) }
            } else if let seat = t.seat, !hasRiders(t), !friends.contains(where: { $0.heading === t }) {
                options.append((t, seat, t.kind == .swing ? d - 4 : d))
            }
        }
        guard let pick = options.min(by: { $0.d < $1.d }) else { return false }
        let thing = pick.thing, seat = pick.seat
        let spot = village.clampToWorld(thing.spot(from: f.walker.ground))
        f.heading = thing
        f.headingSeat = seat
        f.spot = spot
        f.walker.walkSpeed = 2.2
        travel(f.walker, to: spot, level: level) { [weak self, weak f] in
            guard let self, let f else { return }
            f.spot = nil
            guard f.heading === thing, simd_distance(f.walker.ground, spot) < 1.3, self.myTarget !== thing || thing.kind == .merry else {
                f.heading = nil
                f.headingSeat = nil
                return
            }
            self.friendHops(f, onto: seat, of: thing)
        }
        return true
    }

    private func friendHops(_ f: Friend, onto seat: Entity, of thing: Interactive) {
        f.walker.hop(onto: seat) { [weak self, weak f] in
            guard let self, let f else { return }
            f.walker.sit(on: seat, thing: thing)
            let stillWanted = f.heading === thing
            f.heading = nil
            f.headingSeat = nil
            if stillWanted {
                if thing.mount == nil { thing.isOn = true }
                f.playLeft = Float.random(in: 14...24)
            } else {
                self.friendGetsOff(f)
            }
        }
    }

    // MARK: - Riding along

    private func freeSeat(on m: Mount, for f: Friend) -> Entity? {
        m.friendSeats.first { s in
            !friends.contains { $0 !== f && ($0.walker.ride?.anchor === s || ($0.heading === m.thing && $0.headingSeat === s)) }
        }
    }

    /// Runs to the car (it may be moving already) and hops on.
    private func board(_ f: Friend, _ m: Mount, _ seat: Entity) {
        let w = f.walker
        let at = flat(seat.position(relativeTo: nil))
        let near = simd_distance(w.ground, at)
        if near < (m.style == .boat ? 2.8 : 1.9), w.level == 0 {
            f.heading = m.thing
            friendHops(f, onto: seat, of: m.thing)
            return
        }
        if f.heading === m.thing, w.isWalking, f.cooldown > 0 { return }
        f.heading = m.thing
        f.cooldown = 1.2
        w.walkSpeed = 3.7
        // Not into the sea after the boat: it waits at the edge of the water.
        let target = m.style == .boat ? SIMD2<Float>(at.x, max(at.y, -0.9)) : at
        if simd_distance(w.ground, target) > 0.4 { travel(w, to: target, level: 0) }
    }

    func friendGetsOff(_ f: Friend) {
        guard let ride = f.walker.leaveRide() else { return }
        let thing = ride.thing
        f.playPause = Float.random(in: 12...22)
        f.idle = 0
        if let m = thing.mount {
            stepDown(f.walker, from: m)
            return
        }
        thing.isOn = hasRiders(thing)
        let spot: SIMD2<Float>
        if thing.kind == .merry {
            var d = f.walker.ground - thing.center
            if simd_length(d) < 0.01 { d = SIMD2<Float>(0, 1) }
            spot = village.clampToWorld(thing.center + simd_normalize(d) * max(2.1, thing.standRadius))
        } else {
            spot = village.clampToWorld(thing.spot(from: f.walker.ground))
        }
        f.walker.hop(to: SIMD3<Float>(spot.x, village.floorY(at: spot, level: f.walker.level), spot.y), yaw: f.walker.yaw)
    }
}
