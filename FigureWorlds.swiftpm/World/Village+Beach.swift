import RealityKit
import UIKit

/// Sunny Beach: warm sand with an umbrella, loungers, a sandcastle, palms and crabs, and the sea.
/// Anyone can simply walk in: the sand slopes down to a reef under the water with corals, seaweed,
/// fish, clams and bubbles. Everybody can breathe down there. A sailing boat waits by the shore.
extension Village {
    static let sand: UInt32 = 0xF3DFB2
    static let seaLevel: Float = -0.3
    /// The sand starts sloping down at z = 0 and is flat again from z = -10.
    static let seaSlope: Float = 10
    static let seaDepth: Float = 4.2

    static func beachHeight(_ p: SIMD2<Float>) -> Float {
        -seaDepth * min(1, max(0, -p.y / seaSlope))
    }

    /// The boat stays where the water is deep enough.
    func keepOnWater(_ p: SIMD2<Float>) -> SIMD2<Float> {
        var q = SIMD2<Float>(p.x, min(p.y, -1.7))
        let far: Float = 15.6
        if simd_length(q) > far { q *= far / simd_length(q) }
        q.y = min(q.y, -1.7)
        return q
    }

    // MARK: - Ground and sea

    func buildSeaFloor() {
        water = Self.seaLevel
        let slopeLength = simd_length(SIMD2<Float>(Self.seaSlope, Self.seaDepth))
        let slope = atan(Self.seaDepth / Self.seaSlope)
        func slab(_ length: Float, _ hex: UInt32, at p: SIMD3<Float>, tilt: Float) {
            let size = SIMD3<Float>(160, 1, length)
            let e = ModelEntity(mesh: .generateBox(size: size), materials: [Self.mat(hex)])
            e.orientation = rotX(-tilt)
            e.position = p - rotX(-tilt).act([0, 0.5, 0])
            root.addChild(e)
            Self.makeSolid(e, .generateBox(size: size))
            tapTargets[ObjectIdentifier(e)] = .ground
            grounds.append((entity: e, hex: hex))
        }
        slab(60, Self.sand, at: [0, 0, 30], tilt: 0)
        slab(slopeLength, 0xEFD9AA, at: [0, -Self.seaDepth / 2, -Self.seaSlope / 2], tilt: slope)
        slab(80, 0xE9D6AE, at: [0, -Self.seaDepth, -Self.seaSlope - 40], tilt: 0)
        // Only what is dry gets snow on it.
        grounds.removeLast(2)

        // The sea: see-through, so he can watch his figure walk in.
        var m = PhysicallyBasedMaterial()
        m.baseColor = .init(tint: UIColor(hex: 0x35B4E0))
        m.roughness = 0.6
        m.specular = 0.15   // no blinding sun on the water
        m.metallic = .init(floatLiteral: 0)
        m.blending = .transparent(opacity: .init(floatLiteral: 0.55))
        m.faceCulling = .none
        let sea = ModelEntity(mesh: .generatePlane(width: 320, depth: 190), materials: [m])
        sea.position = [0, Self.seaLevel, -95 + 1]
        root.addChild(sea)
        ambient["sea"] = [sea]

        // Farther out it is a deeper blue, up to the edge of the sky.
        let deep = ModelEntity(mesh: .generatePlane(width: 400, depth: 170), materials: [Self.mat(0x3FA9D6, rough: 0.35)])
        deep.position = [0, Self.seaLevel - 0.12, -24 - 85]
        deep.components.set(DynamicLightShadowComponent(castsShadow: false))
        root.addChild(deep)
        ambient["deep"] = [deep]
        // Behind the rocks the sea floor fades into the blue.
        box([400, 0.1, 170], 0x4FB8DA, at: [0, -Self.seaDepth, -19.6 - 85], corner: 0, in: root)

        // Two soft lines of foam that slide up and down the sand.
        var foam: [Entity] = []
        for i in 0..<2 {
            var white = UnlitMaterial(color: UIColor(hex: 0xFFFFFF), applyPostProcessToneMap: false)
            white.blending = .transparent(opacity: .init(floatLiteral: i == 0 ? 0.75 : 0.4))
            white.faceCulling = .none
            guard let mesh = Self.ribbon(length: 44, width: i == 0 ? 0.2 : 0.12, seed: Float(i) * 2) else { continue }
            let line = ModelEntity(mesh: mesh, materials: [white])
            line.orientation = rotX(-slope)
            root.addChild(line)
            foam.append(line)
        }
        ambient["foam"] = foam

        // Hills behind the beach, so the edge of the world is never seen.
        for (x, z, r, hex) in [(Float(-34), Float(30), Float(16), UInt32(0x8CCB6E)), (22, 39, 17, 0x86C766), (-12, 44, 16, 0x93D277), (44, 24, 14, 0x8CCB6E)] {
            sphere(r, hex, at: [x, -r * 0.55, z], in: root)
        }
    }

    /// A wavy flat strip along x.
    private static func ribbon(length: Float, width: Float, seed: Float) -> MeshResource? {
        var points: [SIMD3<Float>] = []
        var faces: [UInt32] = []
        let n = 110
        for k in 0...n {
            let x = (Float(k) / Float(n) - 0.5) * length
            let z = 0.22 * sin(x * 0.9 + seed) + 0.1 * sin(x * 2.3 + seed * 3)
            let w = width * (0.75 + 0.35 * sin(x * 1.7 + seed))
            points.append([x, 0, z - w / 2])
            points.append([x, 0, z + w / 2])
            if k < n {
                let j = UInt32(k * 2)
                faces += [j, j + 1, j + 2, j + 1, j + 3, j + 2]
            }
        }
        var d = MeshDescriptor(name: "foam")
        d.positions = MeshBuffers.Positions(points)
        d.primitives = .triangles(faces)
        return try? MeshResource.generate(from: [d])
    }

    // MARK: - The place

    func buildBeach() {
        start = SIMD2<Float>(0, 5.6)

        umbrella(at: [-5.2, 3.6])
        lounger(id: "lounger0", at: [-6.3, 3.4], color: 0xFF8FB1)
        lounger(id: "lounger1", at: [-4.1, 3.4], color: 0x8ED3F5)
        umbrella(at: [8.6, 5.6], color: 0x7FD8BE)
        lounger(id: "lounger2", at: [7.4, 5.4], color: 0xFFD45C)
        sandcastle(at: [3.6, 2.6])
        for (i, p) in [SIMD2<Float>(7.5, 1.4), [-9.5, 1.7]].enumerated() { crab(id: "crab\(i)", at: p) }
        buildSwing(id: "swing", at: [-10.5, 8.4], color: 0x5DA9E9)
        buildSwing(id: "swing1", at: [-7.9, 10.4], color: 0xFFD45C)
        buildSailBoat(at: [2.2, -1.75], yaw: .pi)

        for (p, s) in [(SIMD2<Float>(-12.8, 4.2), Float(1.1)), ([-3.4, 12.6], 1), ([5.2, 11.8], 1.1), ([12.4, 8.2], 1), ([13.9, 3.4], 0.95), ([0.8, 15.2], 1.05)] {
            palm(at: p, size: s, solid: true)
        }
        for i in 0..<17 {
            let a = -1.32 + Float(i) / 16 * 2.64
            let r = 20.5 + Float((i * 7) % 5)
            palm(at: [r * sin(a), r * cos(a)], size: 1.1 + Float((i * 3) % 4) * 0.12, solid: false)
        }

        // Beach balls (they float), shells to carry.
        for (i, b) in [(SIMD2<Float>(-2.2, 3.2), UInt32(0xE94F64)), ([5.8, 7.6], 0x5DA9E9), ([-1.4, -1.6], 0xFFD45C)].enumerated() {
            let ball = makeBall(id: "ball\(i)", radius: 0.32, hex: b.1, kind: .kick, mass: 0.35)
            ball.entity.position = [b.0.x, max(height(at: b.0), Self.seaLevel - 0.1) + 0.322, b.0.y]
            ball.home = ball.entity.transform
        }
        let shells: [(SIMD2<Float>, UInt32)] = [
            ([1.6, 1.2], 0xFFB7C6), ([-3.4, 0.9], 0xFFE3C2), ([5.6, 0.7], 0xD9C2F0), ([-7.4, 0.8], 0xFFD6A0),
            ([-1.8, -10.6], 0xFFB7C6), ([3.0, -11.6], 0xBFE8E0)
        ]
        for (i, s) in shells.enumerated() { shell(id: "shell\(i)", at: s.0, hex: s.1) }

        buildReef()
    }

    private func umbrella(at p: SIMD2<Float>, color: UInt32 = 0xF26D6D) {
        cylinder(h: 2.3, r: 0.045, 0xFFFFFF, at: [p.x, 1.15, p.y], in: root, solid: true)
        cone(h: 0.55, r: 1.45, color, at: [p.x, 2.35, p.y], in: root)
        cone(h: 0.4, r: 0.95, 0xFFFFFF, at: [p.x, 2.49, p.y], in: root)
        sphere(0.07, color, at: [p.x, 2.7, p.y], in: root)
        let i = addCircle(p, 0.12)
        obstacles[i].view = Obstacle.ViewBlock(crown: 1.45, crownBottom: 2.0, top: 2.75)
    }

    /// A low beach chair that looks out over the sea.
    private func lounger(id: String, at p: SIMD2<Float>, color: UInt32) {
        let layout = Layout(origin: p, yaw: .pi)
        let g = group(layout)
        let b = Interactive(id: id, kind: .bench, center: p)
        b.spots = [layout.world([0, 1.25])]
        let base = box([0.8, 0.1, 1.5], color, at: [0, 0.28, 0], corner: 0.05, in: g, solid: true)
        let back = box([0.8, 0.09, 0.65], color, at: [0, 0.47, -0.82], corner: 0.04, in: g)
        back.orientation = rotX(0.75)
        for z: Float in [-0.55, 0.55] { box([0.7, 0.24, 0.07], 0xFFFFFF, at: [0, 0.12, z], corner: 0.02, in: g) }
        let seat = Entity()
        seat.position = [0, 0.33, 0]
        g.addChild(seat)
        b.seat = seat
        addRect(p, half: [0.42, 0.85], yaw: .pi)
        tappable([base, back], .use(b))
        interactives.append(b)
    }

    /// Tap it and it grows: another tower each time, then it starts small again.
    private func sandcastle(at p: SIMD2<Float>) {
        let c = Interactive(id: "sandcastle", kind: .sandcastle, center: p)
        c.standRadius = 1.5
        c.value = 1
        let g = group(Layout(origin: p, yaw: 0.3))
        let wet: UInt32 = 0xDDBB7C
        var parts = [box([1.3, 0.32, 1.3], wet, at: [0, 0.16, 0], corner: 0.06, in: g)]
        let towers: [(SIMD2<Float>, Float, UInt32)] = [([0, 0], 0.95, 0xE94F64), ([-0.55, 0.55], 0.6, 0x5DA9E9), ([0.55, 0.55], 0.6, 0xFFD45C), ([0.55, -0.55], 0.6, 0x7FD8BE), ([-0.55, -0.55], 0.6, 0xC86FC9)]
        for (i, t) in towers.enumerated() {
            let holder = Entity()
            holder.position = [t.0.x, 0, t.0.y]
            g.addChild(holder)
            let r: Float = i == 0 ? 0.3 : 0.22
            parts.append(cylinder(h: t.1, r: r, wet, at: [0, t.1 / 2, 0], in: holder))
            parts.append(cone(h: 0.28, r: r * 1.12, 0xE8CB92, at: [0, t.1 + 0.14, 0], in: holder))
            cylinder(h: 0.26, r: 0.012, 0x9C6B4E, at: [0, t.1 + 0.38, 0], in: holder)
            box([0.16, 0.1, 0.012], t.2, at: [0.085, t.1 + 0.45, 0], corner: 0.004, in: holder)
            holder.scale = SIMD3<Float>(repeating: i == 0 ? 1 : 0.01)
            holder.isEnabled = i == 0
            c.parts["tower\(i)"] = holder
        }
        addCircle(p, 0.95)
        tappable(parts, .use(c))
        interactives.append(c)
    }

    private func crab(id: String, at p: SIMD2<Float>) {
        let c = Interactive(id: id, kind: .crab, center: p)
        c.fromAfar = true
        c.phase = p.x
        let g = Entity()
        g.position = [p.x, 0, p.y]
        root.addChild(g)
        let red: UInt32 = 0xF0705A
        let body = sphere(0.19, red, at: [0, 0.16, 0], in: g)
        body.scale = [1.25, 0.65, 0.9]
        var parts = [body]
        for side: Float in [-1, 1] {
            parts.append(sphere(0.085, red, at: [0.28 * side, 0.2, 0.15], in: g))
            sphere(0.035, 0xFFFFFF, at: [0.07 * side, 0.32, 0.1], in: g)
            sphere(0.02, 0x2E3440, at: [0.07 * side, 0.33, 0.13], in: g)
            for k in 0..<3 {
                cylinder(h: 0.2, r: 0.015, red, at: [0.26 * side, 0.08, -0.08 + Float(k) * 0.08], rotation: rotZ(side * 0.8), in: g)
            }
        }
        c.parts["crab"] = g
        tappable(parts, .use(c))
        interactives.append(c)
    }

    private func shell(id: String, at p: SIMD2<Float>, hex: UInt32) {
        let e = ModelEntity(mesh: .generateSphere(radius: 0.13), materials: [Self.mat(hex, rough: 0.4)])
        for k in 0..<3 {
            let rib = sphere(0.115 - Float(k) * 0.02, k % 2 == 0 ? 0xFFFFFF : hex, at: [0, 0.03 + Float(k) * 0.045, 0], in: e)
            rib.scale = [1, 0.6, 1]
        }
        let shape = ShapeResource.generateSphere(radius: 0.13)
        e.collision = CollisionComponent(shapes: [shape])
        e.physicsBody = PhysicsBodyComponent(
            massProperties: .init(shape: shape, mass: 0.2),
            material: .generate(staticFriction: 1, dynamicFriction: 0.9, restitution: 0.1), mode: .dynamic)
        e.physicsBody?.angularDamping = 6   // shells lie still on the slope
        e.position = [p.x, height(at: p) + 0.14, p.y]
        root.addChild(e)
        let prop = Prop(id: id, kind: .carry, entity: e, radius: 0.16, lift: 0.13, mass: 0.2)
        prop.home = e.transform
        props.append(prop)
        tapTargets[ObjectIdentifier(e)] = .prop(prop)
    }

    // MARK: - The reef

    private func buildReef() {
        let floor = -Self.seaDepth
        // Corals in groups, with wide paths of sand between.
        let groups: [(SIMD2<Float>, UInt32, UInt32)] = [
            ([-5.4, -9.2], 0xFF8FA3, 0xFFC36B), ([5.6, -9.6], 0xB58CF0, 0xFF9E7A), ([-9.6, -11.8], 0x6FD6C0, 0xFF8FA3),
            ([9.4, -12.4], 0xFFC36B, 0x6FD6C0), ([0.4, -15.4], 0xFF9E7A, 0xB58CF0), ([-4.2, -14.8], 0xFFD45C, 0xF07FB4)
        ]
        for (i, g) in groups.enumerated() { coral(at: g.0, g.1, g.2, turn: Float(i)) }

        // A stone arch to go through.
        for s: Float in [-1, 1] {
            let p = SIMD2<Float>(4.6 + s * 1.5, -13.6)
            for k in 0..<3 {
                let b = sphere(0.55 - Float(k) * 0.04, k % 2 == 0 ? 0xA8A0A8 : 0x968E9C, at: [p.x - s * Float(k) * 0.12, floor + 0.35 + Float(k) * 0.62, p.y], in: root)
                b.scale = [1, 0.95, 1.1]
            }
            addCircle(p, 0.55)
        }
        let top = sphere(0.6, 0xA8A0A8, at: [4.6, floor + 2.25, -13.6], in: root)
        top.scale = [2.5, 0.65, 1]

        // Seaweed that sways.
        var weeds: [Entity] = []
        let spots: [SIMD2<Float>] = [[-7.2, -9.9], [-2.6, -9.0], [3.2, -8.8], [7.8, -10.6], [-11.4, -10.2], [11.2, -10.6], [-7, -14.2], [2.2, -14.4], [7.4, -14.4], [-1.6, -13.2]]
        for (i, p) in spots.enumerated() {
            for j in 0..<3 {
                let a = Float(j) * 2.1 + Float(i)
                let q = p + SIMD2<Float>(sin(a), cos(a)) * 0.24
                var parent: Entity = root
                var at = SIMD3<Float>(q.x, height(at: q), q.y)
                for k in 0..<4 {   // four leaves on top of each other, each bends a little more
                    let joint = Entity()
                    joint.position = at
                    joint.name = "\(k)"
                    parent.addChild(joint)
                    let leaf = box([0.17 - Float(k) * 0.03, 0.44, 0.03], j == 1 ? 0x6CC06A : 0x4BAA74, at: [0, 0.2, 0], corner: 0.012, in: joint)
                    leaf.orientation = rotY(a)
                    weeds.append(joint)
                    parent = joint
                    at = [0, 0.38, 0]
                }
            }
        }
        ambient["weeds"] = weeds

        for (i, p) in [SIMD2<Float>(-2.0, -11.4), [7.0, -11.4]].enumerated() { clam(id: "clam\(i)", at: p) }
        for (i, p) in [SIMD2<Float>(2.0, -10.4), [-7.6, -12.9], [10.8, -9.4]].enumerated() { bubbles(id: "bubbles\(i)", at: p) }
        let schools: [(SIMD2<Float>, UInt32, Float)] = [([-3.6, -11.2], 0xFFB347, 1.5), ([3.4, -12], 0x59C3F0, 1.9), ([-9.4, -9.8], 0xFFE066, 1.3), ([8.6, -9.4], 0xFF8FB1, 1.4), ([-1.4, -15], 0x9BE07A, 1.2)]
        for (i, s) in schools.enumerated() { fishSchool(id: "fish\(i)", at: s.0, hex: s.1, reach: s.2, high: 1.0 + Float(i % 3) * 0.45) }

        // Starfish lying about.
        for (i, p) in [SIMD2<Float>(-0.6, -8.6), [4.2, -11], [-6.4, -11.4], [9.6, -10.8], [1.6, -13]].enumerated() {
            let star = Entity()
            star.position = [p.x, height(at: p) + 0.04, p.y]
            star.orientation = rotY(Float(i))
            root.addChild(star)
            for k in 0..<5 {
                let arm = sphere(0.12, [0xFF9E5E, 0xF0705A, 0xF7B84B][i % 3], at: [0.13 * sin(Float(k) * 1.257), 0, 0.13 * cos(Float(k) * 1.257)], in: star)
                arm.scale = [0.55, 0.35, 1.2]
                arm.orientation = rotY(Float(k) * 1.257)
            }
        }
        // Where the walking stops, rounded rocks instead of a fence.
        for i in 0..<19 {
            let a = .pi - 1.02 + Float(i) / 18 * 2.04
            let p = SIMD2<Float>(sin(a), cos(a)) * 18.4
            let r = 0.8 + Float((i * 5) % 4) * 0.22
            let rock = sphere(r, i % 2 == 0 ? 0xA8A0A8 : 0x968E9C, at: [p.x, height(at: p) + r * 0.3, p.y], in: root)
            rock.scale = [1.3, 0.9, 1]
        }
    }

    private func coral(at p: SIMD2<Float>, _ a: UInt32, _ b: UInt32, turn: Float) {
        let g = Entity()
        g.position = [p.x, height(at: p), p.y]
        g.orientation = rotY(turn * 1.3)
        root.addChild(g)
        let rock = sphere(0.8, 0xA8A0A8, at: [0, 0.1, 0], in: g)
        rock.scale = [1.1, 0.6, 1]
        // A branching coral, a round brain coral, and a few tubes.
        for k in 0..<6 {
            let t = Float(k) / 6 * 2 * .pi
            let branch = Entity()
            branch.position = [-0.2, 0.4, 0]
            branch.orientation = rotY(t) * rotZ(0.5)
            g.addChild(branch)
            cylinder(h: 0.8, r: 0.065, a, at: [0, 0.4, 0], in: branch)
            sphere(0.1, a, at: [0, 0.82, 0], in: branch)
            cylinder(h: 0.34, r: 0.05, a, at: [0.12, 0.52, 0], rotation: rotZ(-0.8), in: branch)
            sphere(0.075, a, at: [0.25, 0.64, 0], in: branch)
        }
        let brain = sphere(0.36, b, at: [0.62, 0.32, 0.38], in: g)
        brain.scale = [1, 0.8, 1]
        for k in 0..<3 {
            let h = 0.45 + Float(k) * 0.16
            let q = SIMD3<Float>(0.28 + Float(k) * 0.17, h / 2 + 0.25, -0.5 + Float(k % 2) * 0.16)
            cylinder(h: h, r: 0.09, b, at: q, in: g)
            cylinder(h: 0.02, r: 0.06, 0x6A5A7A, at: [q.x, q.y + h / 2 + 0.002, q.z], in: g)
        }
        addCircle(p, 0.95)
    }

    /// Opens slowly to show a pearl, and closes again by itself.
    private func clam(id: String, at p: SIMD2<Float>) {
        let c = Interactive(id: id, kind: .clam, center: p)
        let layout = Layout(origin: p, yaw: yawFacing(from: p, to: [p.x * 0.3, 0]))
        c.spots = [layout.world([0, 1.2])]
        let g = group(layout)
        g.position.y = height(at: p)
        let hex: UInt32 = 0xD8B4E8
        let low = sphere(0.55, hex, at: [0, 0.14, 0], in: g)
        low.scale = [1.1, 0.35, 0.85]
        let inside = sphere(0.48, 0xFFE3EE, at: [0, 0.21, 0.02], in: g)
        inside.scale = [1.05, 0.28, 0.8]
        glow(0.13, 0xFFFDF2, at: [0, 0.4, 0.08], in: g)
        let hinge = Entity()
        hinge.position = [0, 0.24, -0.42]
        g.addChild(hinge)
        let lid = sphere(0.56, hex, at: [0, 0.07, 0.42], in: hinge)
        lid.scale = [1.1, 0.4, 0.88]
        for k in -2...2 {
            let rib = sphere(0.12, 0xC79ADB, at: [Float(k) * 0.2, 0.2 - abs(Float(k)) * 0.03, 0.46], in: hinge)
            rib.scale = [0.5, 0.7, 3]
        }
        c.parts["lid"] = hinge
        addCircle(p, 0.6)
        tappable([low, lid], .use(c))
        interactives.append(c)
    }

    /// Bubbles rise from here all the time; a tap makes a lot of them.
    private func bubbles(id: String, at p: SIMD2<Float>) {
        let v = Interactive(id: id, kind: .bubbles, center: p)
        v.standRadius = 1.0
        let y = height(at: p)
        let stone = cylinder(h: 0.24, r: 0.34, 0x968E9C, at: [p.x, y + 0.1, p.y], in: root)
        let hole = cylinder(h: 0.02, r: 0.18, 0xBFF0FF, at: [p.x, y + 0.23, p.y], in: root)
        var m = UnlitMaterial(color: UIColor(hex: 0xE8FAFF), applyPostProcessToneMap: false)
        m.blending = .transparent(opacity: .init(floatLiteral: 0.6))
        let mesh = MeshResource.generateSphere(radius: 0.09)
        for i in 0..<16 {
            let b = ModelEntity(mesh: mesh, materials: [m])
            b.isEnabled = false
            root.addChild(b)
            v.parts["bubble\(i)"] = b
        }
        v.floatY = y
        addCircle(p, 0.36)
        tappable([stone, hole], .use(v))
        interactives.append(v)
    }

    /// Fish going round together. A tap (from anywhere) makes them swim a quick happy round.
    private func fishSchool(id: String, at p: SIMD2<Float>, hex: UInt32, reach: Float, high: Float) {
        let s = Interactive(id: id, kind: .fish, center: p)
        s.fromAfar = true
        s.ringRadius = reach
        s.floatY = height(at: p) + high
        var parts: [ModelEntity] = []
        for i in 0..<6 {
            let f = Entity()
            root.addChild(f)
            let body = sphere(0.15, hex, at: .zero, in: f)
            body.scale = [0.5, 0.75, 1.25]
            let band = sphere(0.12, 0xFFFFFF, at: [0, 0, 0.045], in: f)
            band.scale = [0.7, 0.98, 0.35]
            let tail = Entity()
            tail.position = [0, 0, -0.17]
            f.addChild(tail)
            box([0.025, 0.17, 0.12], hex, at: [0, 0, -0.05], corner: 0.01, in: tail)
            for x: Float in [-0.06, 0.06] { sphere(0.022, 0x2E3440, at: [x, 0.03, 0.12], in: f) }
            s.parts["fish\(i)"] = f
            s.parts["tail\(i)"] = tail
            parts.append(body)
        }
        tappable(parts, .use(s))
        interactives.append(s)
    }

    // MARK: - Moving

    /// Called from updateAmbient: the sea breathes, the foam slides, the seaweed sways.
    func updateSea(_ dt: Float, _ t: Float) {
        guard let sea = ambient["sea"]?.first else { return }
        let wave = 0.035 * sin(t * 0.8)
        sea.position.y = Self.seaLevel + wave
        water = Self.seaLevel + wave
        for (i, line) in (ambient["foam"] ?? []).enumerated() {
            let y = Self.seaLevel + wave * 1.5 + 0.03 - Float(i) * 0.12
            line.position = [0.3 * sin(t * 0.3 + Float(i)), y + 0.025, y / Self.seaDepth * Self.seaSlope]
        }
        for (i, w) in (ambient["weeds"] ?? []).enumerated() {
            let k = Float(i % 4)
            w.orientation = rotZ(0.1 * sin(t * 1.1 + Float(i / 4) * 0.7 - k * 0.6)) * rotX(0.06 * sin(t * 0.9 + Float(i / 4)))
        }
    }
}
