import RealityKit
import UIKit

/// Something he steers himself: the little car, the train, the sailing boat, or a big dinosaur.
/// Tap it to climb on, tap the ground to go there, tap it again to climb off. It waits where he
/// left it. It moves slowly and evenly, walks round everything and never crashes.
@MainActor
final class Mount {
    enum Style { case car, train, boat, dino }

    let id: String
    let style: Style
    let entity = Entity()
    let thing: Interactive
    /// His seat, and the seats for friends.
    let seat = Entity()
    var friendSeats: [Entity] = []
    /// The train's wagons; each follows where the engine went, this far behind.
    var wagons: [(entity: Entity, behind: Float)] = []
    var wheels: [Entity] = []
    var wheelRadius: Float = 0.2
    /// The dinosaur itself.
    var rig: FigureRig?

    var speed: Float = 3
    var turnSpeed: Float = 2.2
    /// How wide it is for walkers, pushing toys and climbing off.
    var radius: Float = 0.8
    /// The camera steps back this much while riding.
    var cameraBack: Float = 1.5

    let home: (p: SIMD2<Float>, yaw: Float)
    private(set) var position: SIMD2<Float>
    private(set) var yaw: Float
    private(set) var velocity: SIMD2<Float> = .zero
    var obstacles: [Int] = []

    private var goal: SIMD2<Float>?
    private var waypoints: [SIMD2<Float>] = []
    private var onArrive: (@MainActor () -> Void)?
    private var now: Float = 0
    private var best: Float = .infinity
    private var stuck: Float = 0
    private var rolled: Float = 0
    private var trail: [SIMD2<Float>] = []
    private var bob: Float = 0

    var isMoving: Bool { goal != nil }

    init(id: String, style: Style, at p: SIMD2<Float>, yaw: Float, thing: Interactive) {
        self.id = id
        self.style = style
        self.thing = thing
        home = (p, yaw)
        position = p
        self.yaw = yaw
        entity.addChild(seat)
    }

    /// Puts it down somewhere, standing still, the wagons in a straight line behind.
    func place(at p: SIMD2<Float>, yaw: Float, village: Village) {
        position = p
        self.yaw = yaw
        velocity = .zero
        stop()
        let back = SIMD2<Float>(-sin(yaw), -cos(yaw))
        trail = (0...60).map { p + back * (Float($0) * 0.12) }
        show(village)
        thing.center = p
    }

    func go(to p: SIMD2<Float>, via: [SIMD2<Float>], then: (@MainActor () -> Void)? = nil) {
        goal = p
        waypoints = via
        onArrive = then
        best = .infinity
        stuck = 0
    }

    func stop() {
        goal = nil
        waypoints = []
        onArrive = nil
        now = 0
    }

    func update(_ dt: Float, village: Village, ridden: Bool) {
        bob += dt
        let before = position
        if let goal {
            let target = waypoints.first ?? goal
            let d = target - position
            let dist = simd_length(d)
            if dist < (waypoints.isEmpty ? 0.3 : 0.7) {
                next()
            } else {
                // Like a real car: turn the front toward the target and roll forward.
                let turn = angleDiff(atan2(d.x, d.y), yaw)
                yaw += max(-turnSpeed * dt, min(turnSpeed * dt, turn))
                let want = min(speed, waypoints.isEmpty ? dist * 1.6 + 0.3 : speed) * max(0.1, cos(turn))
                now = ease(now, want, dt * 3)
                var p = position + SIMD2<Float>(sin(yaw), cos(yaw)) * (now * dt)
                p = style == .boat ? village.keepOnWater(p) : village.resolve(p, radius: radius * 0.8)
                position = p
                if dist < best - 0.03 {
                    best = dist
                    stuck = 0
                } else {
                    stuck += dt
                    if stuck > 2.4 { next() }
                }
            }
        }
        velocity = (position - before) / max(dt, 0.0001)
        let moved = simd_distance(position, before)
        rolled += moved
        if moved > 0, trail.first.map({ simd_distance($0, position) > 0.1 }) ?? true {
            trail.insert(position, at: 0)
            if trail.count > 80 { trail.removeLast(trail.count - 80) }
        }
        rig?.setWalking(isMoving && simd_length(velocity) > 0.2)
        rig?.update(deltaTime: Double(dt))
        if ridden || style == .boat { show(village) }
    }

    private func next() {
        best = .infinity
        stuck = 0
        if !waypoints.isEmpty {
            waypoints.removeFirst()
            return
        }
        goal = nil
        now = 0
        let done = onArrive
        onArrive = nil
        done?()
    }

    private func show(_ village: Village) {
        if style == .boat, let water = village.water {
            entity.position = [position.x, water + 0.03 * sin(bob * 1.5), position.y]
            entity.orientation = rotY(yaw) * rotZ(0.03 * sin(bob * 1.1)) * rotX(0.02 * sin(bob * 1.4))
        } else {
            // Over a crater's rim the nose goes up and down again, softly.
            let ahead = SIMD2<Float>(sin(yaw), cos(yaw)) * 0.8
            let front = village.height(at: position + ahead), back = village.height(at: position - ahead)
            let onRims = village.scene == .moon
            entity.position = [position.x, onRims ? max(village.height(at: position), (front + back) / 2) : village.height(at: position), position.y]
            entity.orientation = onRims ? rotY(yaw) * rotX(-atan2(front - back, 1.6)) : rotY(yaw)
        }
        for w in wheels { w.orientation = rotX(rolled / wheelRadius) }
        var ahead = position
        var aheadYaw = yaw
        for w in wagons {
            let p = behind(w.behind)
            if simd_distance(p, ahead) > 0.05 { aheadYaw = yawFacing(from: p, to: ahead) }
            w.entity.position = [p.x, 0, p.y]
            w.entity.orientation = rotY(aheadYaw)
            ahead = p
        }
    }

    /// The spot `d` metres back along the way it came.
    private func behind(_ d: Float) -> SIMD2<Float> {
        var last = position
        var left = d
        for p in trail {
            let step = simd_distance(p, last)
            if step >= left && step > 0 { return last + (p - last) * (left / step) }
            left -= step
            last = p
        }
        return last
    }

    /// Walkers go round it while it is parked.
    func setParked(_ parked: Bool, in village: Village) {
        thing.center = position
        let spots = [position] + wagons.map { flat($0.entity.position) }
        for (k, i) in obstacles.enumerated() where k < spots.count {
            village.moveObstacle(i, to: spots[k], enabled: parked)
        }
    }
}

extension Village {
    var mounts: [Mount] { interactives.compactMap { $0.mount } }

    private func newMount(_ id: String, _ style: Mount.Style, at p: SIMD2<Float>, yaw: Float) -> Mount {
        let thing = Interactive(id: id, kind: .mount, center: p)
        let m = Mount(id: id, style: style, at: p, yaw: yaw, thing: thing)
        thing.mount = m
        thing.seat = m.seat
        root.addChild(m.entity)
        return m
    }

    private func finish(_ m: Mount, taps: [ModelEntity], obstacleRadius: Float?) {
        tappable(taps, .use(m.thing))
        interactives.append(m.thing)
        m.place(at: m.home.p, yaw: m.home.yaw, village: self)
        if let r = obstacleRadius {
            m.obstacles = [addCircle(m.position, r)] + m.wagons.map { addCircle(flat($0.entity.position), r) }
        }
        m.thing.standRadius = m.radius + 0.6
    }

    private func friendSeat(_ m: Mount, at p: SIMD3<Float>, in parent: Entity) {
        let s = Entity()
        s.position = p
        parent.addChild(s)
        m.friendSeats.append(s)
    }

    private func wheel(_ m: Mount, at p: SIMD3<Float>, r: Float, hub: UInt32, in parent: Entity) -> ModelEntity {
        let w = Entity()
        w.position = p
        parent.addChild(w)
        let tire = cylinder(h: 0.16, r: r, 0x3B4252, at: .zero, rotation: rotZ(.pi / 2), in: w)
        cylinder(h: 0.18, r: r * 0.55, hub, at: .zero, rotation: rotZ(.pi / 2), in: w)
        box([0.185, r * 0.9, 0.05], 0xFFFFFF, at: .zero, corner: 0.01, in: w)   // so you can see it turn
        m.wheels.append(w)
        return tire
    }

    // MARK: - The little car

    /// An open toy car: he drives, one friend sits beside him and two sit behind.
    func buildCar(at p: SIMD2<Float>, yaw: Float, color: UInt32) {
        let m = newMount("car", .car, at: p, yaw: yaw)
        m.speed = 3.2
        m.radius = 0.95
        m.wheelRadius = 0.24
        let e = m.entity
        let cream: UInt32 = 0xFFF1D6
        var t: [ModelEntity] = [
            box([1.45, 0.22, 2.3], color, at: [0, 0.32, 0], corner: 0.1, in: e),
            box([1.4, 0.3, 0.62], color, at: [0, 0.52, 0.86], corner: 0.13, in: e),    // the bonnet
            box([1.4, 0.34, 0.2], color, at: [0, 0.54, -1.08], corner: 0.09, in: e),
            box([0.1, 0.26, 1.7], color, at: [-0.67, 0.5, -0.2], corner: 0.05, in: e),
            box([0.1, 0.26, 1.7], color, at: [0.67, 0.5, -0.2], corner: 0.05, in: e),
            box([1.2, 0.08, 0.5], cream, at: [0, 0.45, 0.05], corner: 0.04, in: e),
            box([1.2, 0.3, 0.08], cream, at: [0, 0.6, -0.24], corner: 0.04, in: e),
            box([1.2, 0.08, 0.5], cream, at: [0, 0.45, -0.68], corner: 0.04, in: e)
        ]
        // Bumper, round lamps, and a steering wheel.
        t.append(box([1.5, 0.12, 0.1], 0xE8ECF0, at: [0, 0.28, 1.17], corner: 0.05, in: e))
        for x: Float in [-0.45, 0.45] { t.append(sphere(0.11, 0xFFF4C2, at: [x, 0.55, 1.13], in: e)) }
        t.append(cylinder(h: 0.03, r: 0.17, 0x3B4252, at: [0.33, 0.72, 0.46], rotation: rotX(1.0), in: e))
        for x: Float in [-0.7, 0.7] {
            for z: Float in [-0.75, 0.75] { t.append(wheel(m, at: [x, 0.24, z], r: 0.24, hub: cream, in: e)) }
        }
        m.seat.position = [0.33, 0.49, 0.05]
        friendSeat(m, at: [-0.33, 0.49, 0.05], in: e)
        friendSeat(m, at: [0.33, 0.49, -0.68], in: e)
        friendSeat(m, at: [-0.33, 0.49, -0.68], in: e)
        finish(m, taps: t, obstacleRadius: 1.0)
    }

    // MARK: - The moon buggy

    /// Open, with four big round wheels: he drives, one friend sits beside him and two sit behind.
    func buildBuggy(at p: SIMD2<Float>, yaw: Float) {
        let m = newMount("buggy", .car, at: p, yaw: yaw)
        m.speed = 2.9
        m.radius = 1.0
        m.wheelRadius = 0.36
        let e = m.entity
        let white: UInt32 = 0xF1F3F8, blue: UInt32 = 0x8C9BE8, yellow: UInt32 = 0xFFD98A
        var t: [ModelEntity] = [
            box([1.2, 0.14, 2.2], white, at: [0, 0.46, 0], corner: 0.06, in: e),
            box([1.2, 0.24, 0.4], blue, at: [0, 0.6, 0.92], corner: 0.1, in: e),
            box([1.15, 0.08, 0.5], yellow, at: [0, 0.57, 0.05], corner: 0.04, in: e),
            box([1.15, 0.32, 0.08], yellow, at: [0, 0.74, -0.25], corner: 0.04, in: e),
            box([1.15, 0.08, 0.5], yellow, at: [0, 0.57, -0.7], corner: 0.04, in: e),
            box([1.15, 0.32, 0.08], yellow, at: [0, 0.74, -1.0], corner: 0.04, in: e),
            cylinder(h: 0.03, r: 0.16, 0x3B4252, at: [0.3, 0.88, 0.5], rotation: rotX(1.0), in: e),
            // A little dish on a stick, to the side so it never hides him.
            cylinder(h: 0.9, r: 0.025, 0xC3CAE0, at: [-0.5, 1.1, 0.92], in: e)
        ]
        let bowl = sphere(0.24, white, at: [-0.5, 1.6, 0.92], in: e)
        bowl.scale = [1, 0.35, 1]
        t.append(bowl)
        for x: Float in [-0.4, 0.4] { t.append(glow(0.09, 0xFFF4C2, at: [x, 0.62, 1.13], in: e)) }
        for x: Float in [-0.78, 0.78] {
            for z: Float in [-0.78, 0.78] { t.append(wheel(m, at: [x, 0.36, z], r: 0.36, hub: 0xC3CAE0, in: e)) }
        }
        m.seat.position = [0.3, 0.61, 0.05]
        friendSeat(m, at: [-0.3, 0.61, 0.05], in: e)
        friendSeat(m, at: [0.3, 0.61, -0.7], in: e)
        friendSeat(m, at: [-0.3, 0.61, -0.7], in: e)
        finish(m, taps: t, obstacleRadius: 1.05)
    }

    // MARK: - The train

    /// A small park train without rails: it goes anywhere, and two wagons follow with friends in.
    func buildTrain(at p: SIMD2<Float>, yaw: Float) {
        let m = newMount("train", .train, at: p, yaw: yaw)
        m.speed = 2.7
        m.turnSpeed = 1.7
        m.radius = 0.85
        m.wheelRadius = 0.2
        m.cameraBack = 2.6
        let e = m.entity
        let green: UInt32 = 0x4DAA7D, gold: UInt32 = 0xFFD45C, red: UInt32 = 0xE94F64
        var t: [ModelEntity] = [
            box([0.95, 0.16, 1.7], 0x3B4252, at: [0, 0.3, 0], corner: 0.05, in: e),
            cylinder(h: 0.95, r: 0.33, green, at: [0, 0.7, 0.36], rotation: rotX(.pi / 2), in: e),
            cylinder(h: 0.05, r: 0.35, gold, at: [0, 0.7, 0.84], rotation: rotX(.pi / 2), in: e),
            cylinder(h: 0.05, r: 0.345, gold, at: [0, 0.7, 0.3], rotation: rotX(.pi / 2), in: e),
            cylinder(h: 0.34, r: 0.1, 0x3B4252, at: [0, 1.12, 0.6], in: e),
            cylinder(h: 0.08, r: 0.15, gold, at: [0, 1.3, 0.6], in: e),
            sphere(0.11, gold, at: [0, 1.04, 0.2], in: e),
            box([0.08, 0.34, 0.7], green, at: [-0.43, 0.54, -0.46], corner: 0.03, in: e),
            box([0.08, 0.34, 0.7], green, at: [0.43, 0.54, -0.46], corner: 0.03, in: e),
            box([0.92, 0.4, 0.08], green, at: [0, 0.57, -0.82], corner: 0.03, in: e),
            box([0.95, 0.14, 0.24], red, at: [0, 0.22, 0.92], corner: 0.05, in: e)
        ]
        t.append(glow(0.09, 0xFFF4C2, at: [0, 0.78, 0.88], in: e))
        for x: Float in [-0.46, 0.46] {
            for z: Float in [-0.55, 0, 0.55] { t.append(wheel(m, at: [x, 0.2, z], r: 0.2, hub: red, in: e)) }
        }
        m.seat.position = [0, 0.42, -0.42]

        let colors: [UInt32] = [red, 0x5DA9E9]
        for (i, hex) in colors.enumerated() {
            let w = Entity()
            root.addChild(w)
            m.wagons.append((entity: w, behind: 1.72 + Float(i) * 1.6))
            t.append(box([0.95, 0.14, 1.4], 0x3B4252, at: [0, 0.28, 0], corner: 0.04, in: w))
            t.append(box([0.08, 0.32, 1.4], hex, at: [-0.44, 0.5, 0], corner: 0.03, in: w))
            t.append(box([0.08, 0.32, 1.4], hex, at: [0.44, 0.5, 0], corner: 0.03, in: w))
            t.append(box([0.95, 0.32, 0.08], hex, at: [0, 0.5, 0.67], corner: 0.03, in: w))
            t.append(box([0.95, 0.32, 0.08], hex, at: [0, 0.5, -0.67], corner: 0.03, in: w))
            cylinder(h: 0.34, r: 0.035, 0x6B7280, at: [0, 0.27, 0.8], rotation: rotX(.pi / 2), in: w)
            for x: Float in [-0.46, 0.46] {
                for z: Float in [-0.42, 0.42] { t.append(wheel(m, at: [x, 0.2, z], r: 0.2, hub: gold, in: w)) }
            }
            friendSeat(m, at: [0, 0.38, 0.28], in: w)
        }
        // The second pair of seats fills up after the first.
        for w in m.wagons { friendSeat(m, at: [0, 0.38, -0.32], in: w.entity) }
        finish(m, taps: t, obstacleRadius: 0.8)
    }

    // MARK: - The sailing boat

    func buildSailBoat(at p: SIMD2<Float>, yaw: Float) {
        let m = newMount("sailboat", .boat, at: p, yaw: yaw)
        m.speed = 2.6
        m.turnSpeed = 1.5
        m.radius = 1.0
        m.cameraBack = 2
        let e = m.entity
        let wood: UInt32 = 0xD98A55, cream: UInt32 = 0xFFF1D6
        var t: [ModelEntity] = [
            box([1.25, 0.14, 2.1], wood, at: [0, 0.0, 0], corner: 0.06, in: e),
            box([0.1, 0.34, 2.1], wood, at: [-0.6, 0.18, 0], corner: 0.05, in: e),
            box([0.1, 0.34, 2.1], wood, at: [0.6, 0.18, 0], corner: 0.05, in: e),
            box([1.25, 0.34, 0.1], wood, at: [0, 0.18, -1.02], corner: 0.05, in: e),
            box([0.92, 0.36, 0.3], wood, at: [0, 0.18, 1.12], corner: 0.12, in: e),
            box([0.5, 0.32, 0.3], wood, at: [0, 0.2, 1.34], corner: 0.14, in: e),
            box([1.12, 0.06, 0.34], cream, at: [0, 0.2, -0.12], corner: 0.03, in: e),
            box([1.12, 0.06, 0.34], cream, at: [0, 0.2, -0.72], corner: 0.03, in: e),
            cylinder(h: 2.5, r: 0.04, 0x9C6B4E, at: [0, 1.3, 0.6], in: e)
        ]
        // A striped sail in front of the seats, so it never hides him from behind.
        let stripes: [UInt32] = [0xFFFFFF, 0x8ED3F5, 0xFFFFFF, 0x8ED3F5]
        for (i, hex) in stripes.enumerated() {
            t.append(box([1.25 - Float(i) * 0.26, 0.36, 0.035], hex, at: [0, 1.22 + Float(i) * 0.36, 0.66], corner: 0.01, in: e))
        }
        box([0.3, 0.16, 0.02], 0xE94F64, at: [0.16, 2.62, 0.6], corner: 0.005, in: e)
        m.seat.position = [0.26, 0.23, -0.12]
        friendSeat(m, at: [-0.28, 0.23, -0.12], in: e)
        friendSeat(m, at: [0.28, 0.23, -0.74], in: e)
        friendSeat(m, at: [-0.28, 0.23, -0.74], in: e)
        // It floats, so nobody bumps into it under the water.
        finish(m, taps: t, obstacleRadius: nil)
    }

    // MARK: - The big dinosaur

    /// A big gentle Brachiosaurus with a blanket to sit on.
    func buildRidingDino(at p: SIMD2<Float>, yaw: Float) {
        let m = newMount("bigdino", .dino, at: p, yaw: yaw)
        m.speed = 1.9
        m.turnSpeed = 1.3
        m.radius = 1.1
        m.cameraBack = 3.2
        let rig = FigureRig()
        rig.quiet = true
        rig.headFirst = true
        var look = Look()
        look.animal = .brachiosaurus
        rig.setLook(look)
        rig.root.scale = SIMD3<Float>(repeating: 11)
        rig.root.collision?.filter = Walker.tapOnly
        m.entity.addChild(rig.root)
        m.rig = rig
        m.seat.position = [0, 1.3, -0.1]
        friendSeat(m, at: [0, 1.18, -0.7], in: m.entity)
        tapTargets[ObjectIdentifier(rig.root)] = .use(m.thing)
        finish(m, taps: [], obstacleRadius: 1.0)
    }
}
