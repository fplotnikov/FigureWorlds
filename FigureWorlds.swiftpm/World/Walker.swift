import RealityKit
import Foundation

/// One animal walking around the world: the player's animal or the friend.
///
/// Hierarchy: entity (place on the ground + facing) > rig.root (the Figure Shelf figure, scaled up)
/// and carryAnchor (above the head, for carried things).
@MainActor
final class Walker {
    /// Figure Shelf figures are about 20 cm tall; here they are about 80 cm.
    static let scale: Float = 4
    /// A figure's tap box should not push balls around; it is only for taps. (With an empty mask, taps miss it too.)
    static let tapOnly = CollisionFilter(group: .default, mask: CollisionGroup(rawValue: 1 << 20))
    /// Footprint on the ground.
    static let radius: Float = 0.32

    let entity = Entity()
    let rig = FigureRig()
    let carryAnchor = Entity()

    var walkSpeed: Float = 2.0
    /// 0 = the ground (and downstairs), 1 = upstairs in the big house.
    var level = 0
    var floorY: Float { Float(level) * Village.floorHeight + lift }
    /// How far the ground here is above or below 0 (the sand under the sea).
    private var lift: Float = 0
    /// Sea creatures swim a bit above the sea floor.
    private var swim: Float = 0
    /// On the Moon: hops are higher and slower, and walking has a soft bounce.
    private var floaty = false
    private var bounce: Float = 0
    private var clock: Float = 0
    private(set) var yaw: Float
    private(set) var velocity: SIMD2<Float> = .zero
    private(set) var arrivedStuck = false

    var carrying: Prop?
    /// The thing it is walking to pick up (it should not push it away on the way).
    var ignoreProp: Prop?
    /// Called when it starts walking in the middle of an action, so the buttons can reset.
    var onStopActing: (@MainActor () -> Void)?

    struct Ride {
        let anchor: Entity
        let thing: Interactive
    }

    /// One step of a scripted move (hop, climb, slide).
    struct Key {
        var position: SIMD3<Float>
        var yaw: Float
        var duration: Float
        var hop: Float = 0
        /// Even speed (stairs) instead of easing in and out.
        var linear = false
    }

    private struct Script {
        var from: SIMD3<Float>
        var fromYaw: Float
        var keys: [Key]
        var index = 0
        var t: Float = 0
        var done: (@MainActor () -> Void)?
        /// The last key ends here, also when this moves (a seat in a wagon).
        var landing: Entity?
    }

    private(set) var ride: Ride?
    private var script: Script?
    private var goal: (@MainActor () -> SIMD2<Float>)?
    /// Corners to walk past on the way (around furniture, through doors).
    private var waypoints: [SIMD2<Float>] = []
    private var onArrive: (@MainActor () -> Void)?
    private var faceYaw: Float?
    private var currentSpeed: Float = 0
    private var bestDistance: Float = .infinity
    private var stuckTime: Float = 0

    init(look: Look, at p: SIMD2<Float>, yaw: Float) {
        self.yaw = yaw
        rig.root.scale = SIMD3<Float>(repeating: Self.scale)
        rig.root.collision?.filter = Self.tapOnly
        entity.addChild(rig.root)
        carryAnchor.position = [0, 0.95, 0]
        entity.addChild(carryAnchor)
        entity.position = [p.x, 0, p.y]
        entity.orientation = rotY(yaw)
        rig.setLook(look)
    }

    var ground: SIMD2<Float> { flat(entity.position(relativeTo: nil)) }
    var isWalking: Bool { goal != nil }
    var isBusy: Bool { script != nil }
    var isRiding: Bool { ride != nil }
    /// Where the hop it is in the middle of ends.
    var landing: SIMD2<Float>? { script?.keys.last.map { flat($0.position) } }

    // MARK: - Commands

    func walk(to point: SIMD2<Float>, via: [SIMD2<Float>] = [], then: (@MainActor () -> Void)? = nil) {
        walk(follow: { point }, via: via, then: then)
    }

    /// Walks toward a target that may move (a rolling ball, the other animal).
    func walk(follow target: @escaping @MainActor () -> SIMD2<Float>, via: [SIMD2<Float>] = [],
              then: (@MainActor () -> Void)? = nil) {
        guard script == nil, ride == nil else { return }
        waypoints = via
        if rig.isActing {
            rig.play(nil)
            onStopActing?()
        }
        goal = target
        onArrive = then
        faceYaw = nil
        bestDistance = .infinity
        stuckTime = 0
        arrivedStuck = false
    }

    func stop() {
        goal = nil
        waypoints = []
        onArrive = nil
        rig.setWalking(false)
    }

    func face(_ yaw: Float) { faceYaw = yaw }

    /// Puts the animal down somewhere new (going to another place on the map).
    func reset(at p: SIMD2<Float>, yaw: Float) {
        script = nil
        ride = nil
        goal = nil
        waypoints = []
        onArrive = nil
        faceYaw = nil
        level = 0
        lift = 0
        rig.headFirst = false
        velocity = .zero
        self.yaw = yaw
        entity.position = [p.x, 0, p.y]
        entity.orientation = rotY(yaw)
        rig.setWalking(false)
    }

    func playAction(_ action: FigureAction?) {
        guard script == nil else { return }
        if ride == nil {
            goal = nil
            waypoints = []
            onArrive = nil
        }
        rig.setWalking(false)
        rig.play(action)
    }

    func hop(to p: SIMD3<Float>, yaw: Float, duration: Float = 0.45, height: Float = 0.45,
             then: (@MainActor () -> Void)? = nil) {
        run([Key(position: p, yaw: yaw, duration: duration * (floaty ? 1.7 : 1), hop: height * (floaty ? 1.6 : 1))], then: then)
    }

    func run(_ keys: [Key], then: (@MainActor () -> Void)? = nil) {
        guard !keys.isEmpty else { then?(); return }
        goal = nil
        waypoints = []
        onArrive = nil
        rig.setWalking(false)
        script = Script(from: entity.position(relativeTo: nil), fromYaw: yaw, keys: keys, done: then)
    }

    /// Hops onto a seat, even while it is moving.
    func hop(onto seat: Entity, then: (@MainActor () -> Void)? = nil) {
        let f = seat.orientation(relativeTo: nil).act(SIMD3<Float>(0, 0, 1))
        hop(to: seat.position(relativeTo: nil), yaw: atan2(f.x, f.z), duration: 0.5, height: 0.5, then: then)
        script?.landing = seat
    }

    func sit(on anchor: Entity, thing: Interactive) {
        rig.headFirst = true   // look the way the seat points
        ride = Ride(anchor: anchor, thing: thing)
    }

    func leaveRide() -> Ride? {
        let r = ride
        ride = nil
        rig.headFirst = false
        return r
    }

    // MARK: - Every frame

    func update(_ dt: Float, village: Village, avoid others: [(at: SIMD2<Float>, apart: Float)] = []) {
        defer { rig.update(deltaTime: Double(dt)) }
        clock += dt
        // Sea creatures leave the ground when the water is deep enough, and bob a little.
        let deep = ride == nil && lift < -1.3 && rig.isSwimmer
        swim = ease(swim, deep ? 0.75 + 0.1 * sin(clock * 1.3) : 0, dt * 1.5)
        floaty = village.scene == .moon
        rig.floaty = floaty ? (ride == nil ? 1 : 0.15) : 0
        bounce = ease(bounce, floaty && isWalking ? 0.13 : 0, dt * 3)
        rig.root.position.y = swim + bounce * abs(sin(clock * 3.4))
        carryAnchor.position.y = 0.95 + (floaty ? rig.root.position.y + rig.height * Self.scale : 0)

        if script != nil {
            stepScript(dt)
            velocity = .zero
            return
        }
        if let ride {
            entity.setPosition(ride.anchor.position(relativeTo: nil), relativeTo: nil)
            let q = ride.anchor.orientation(relativeTo: nil)
            entity.setOrientation(q, relativeTo: nil)
            let f = q.act(SIMD3<Float>(0, 0, 1))
            yaw = atan2(f.x, f.z)
            velocity = .zero
            return
        }

        let here = ground
        var next = here
        if let goal {
            if let w = waypoints.first, simd_distance(w, here) < 0.35 {
                nextWaypoint()
            }
            let target = waypoints.first ?? goal()
            let d = target - here
            let dist = simd_length(d)
            if dist < 0.1 && waypoints.isEmpty {
                arrive(stuck: false)
            } else if dist < 0.0001 {
                nextWaypoint()
            } else {
                let want = waypoints.isEmpty ? min(walkSpeed, dist * 2.5 + 0.35) : walkSpeed
                currentSpeed += (want - currentSpeed) * min(1, dt * 6)
                let dir = d / dist
                next = here + dir * min(dist, currentSpeed * dt)
                yaw = turnToward(yaw, atan2(dir.x, dir.y), dt * 9)
                rig.setWalking(true)
                if dist < bestDistance - 0.02 {
                    bestDistance = dist
                    stuckTime = 0
                } else {
                    stuckTime += dt
                    if stuckTime > 0.9 {
                        if waypoints.isEmpty { arrive(stuck: true) } else { nextWaypoint() }
                    }
                }
            }
        } else {
            currentSpeed = 0
            if let f = faceYaw {
                yaw = turnToward(yaw, f, dt * 7)
                if abs(angleDiff(f, yaw)) < 0.02 { faceYaw = nil }
            }
        }

        next = village.resolve(next, radius: Self.radius, level: level)
        for other in others {
            // About 1 m apart: the models are wider than the walk circle.
            let o = Obstacle(center: other.at, shape: .circle(radius: other.apart))
            next = o.pushOut(next, radius: Self.radius)
        }
        if !others.isEmpty { next = village.resolve(next, radius: Self.radius, level: level) }
        // Follow the ground; stepping off something high is a soft drop.
        let ground = level == 0 ? village.height(at: next) : 0
        lift += max(-2.5 * dt, min(2.5 * dt, ground - lift))
        velocity = (next - here) / max(dt, 0.0001)
        entity.position = [next.x, floorY, next.y]
        entity.orientation = rotY(yaw)
    }

    private func nextWaypoint() {
        if !waypoints.isEmpty { waypoints.removeFirst() }
        bestDistance = .infinity
        stuckTime = 0
    }

    private func arrive(stuck: Bool) {
        goal = nil
        waypoints = []
        arrivedStuck = stuck
        currentSpeed = 0
        rig.setWalking(false)
        let done = onArrive
        onArrive = nil
        done?()
    }

    private func stepScript(_ dt: Float) {
        guard var s = script else { return }
        s.t += dt
        var start = s.index == 0 ? s.from : s.keys[s.index - 1].position
        var startYaw = s.index == 0 ? s.fromYaw : s.keys[s.index - 1].yaw
        while s.index < s.keys.count && s.t >= s.keys[s.index].duration {
            s.t -= s.keys[s.index].duration
            start = s.keys[s.index].position
            startYaw = s.keys[s.index].yaw
            s.index += 1
        }
        if s.index >= s.keys.count {
            let last = s.keys[s.keys.count - 1]
            entity.position = s.landing?.position(relativeTo: nil) ?? last.position
            lift = entity.position.y - Float(level) * Village.floorHeight
            yaw = last.yaw
            entity.orientation = rotY(yaw)
            script = nil
            s.done?()
            return
        }
        let key = s.keys[s.index]
        let raw = min(1, s.t / max(key.duration, 0.001))
        let u = key.linear ? raw : smoothStep(raw)
        let goal = s.index == s.keys.count - 1 ? s.landing?.position(relativeTo: nil) ?? key.position : key.position
        var p = start + (goal - start) * u
        p.y += key.hop * sin(.pi * u)
        entity.position = p
        yaw = startYaw + angleDiff(key.yaw, startYaw) * u
        entity.orientation = rotY(yaw)
        script = s
    }
}
