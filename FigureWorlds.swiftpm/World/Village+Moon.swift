import RealityKit
import UIKit

/// The Quiet Moon: soft grey ground with craters, a round moon base to walk into, a little rocket
/// that rises slowly and comes down again, a crater to bounce in, singing stones, a dish that says
/// hello to the Earth, and a buggy to drive. The Earth and the stars are in WorldSky. Everything
/// falls slowly here, so jumps are high and floaty (Walker, FigureRig.floaty).
/// Everything is built in code from simple shapes, like the other places.
extension Village {
    struct Crater {
        let center: SIMD2<Float>
        /// Out to the top of the rim.
        let radius: Float
        let rim: Float
    }

    static let craters = [
        Crater(center: [9, -5], radius: 3.1, rim: 0.5),
        Crater(center: [-8.6, 7.4], radius: 2.5, rim: 0.42),
        Crater(center: [8.4, 9.2], radius: 2.1, rim: 0.36)
    ]
    /// The rim's slopes: this wide inside and outside.
    static let craterInside: Float = 0.95, craterOutside: Float = 1.4
    static let rocketCenter = SIMD2<Float>(0, -8.2)
    static let moonGround: UInt32 = 0xA6ABBF

    /// Flat ground, with a soft round rim about each crater.
    static func moonHeight(_ p: SIMD2<Float>) -> Float {
        craters.reduce(0) { max($0, rimHeight($1, simd_distance(p, $1.center))) }
    }

    private static func rimHeight(_ c: Crater, _ d: Float) -> Float {
        d < c.radius ? c.rim * smoothStep((d - c.radius + craterInside) / craterInside)
            : c.rim * smoothStep((c.radius + craterOutside - d) / craterOutside)
    }

    func buildMoon() {
        start = SIMD2<Float>(0, 3.3)
        for c in Self.craters { crater(c) }
        bouncer(at: Self.craters[0].center)
        moonBase(at: [-10.4, -6.6], size: 2.6)
        rocket(at: Self.rocketCenter)
        dish(at: [-4.4, -12.6])
        singingStones()
        buildBuggy(at: [4.4, 1.6], yaw: -2.5)
        buildSwing(id: "swing", at: [13.6, 2.6], color: 0x8C9BE8)
        bench(id: "bench0", at: [2.7, 7.2])
        bench(id: "bench1", at: [-2.7, 7.2])
        flag(at: [3.1, -10.4])

        for (i, p) in [SIMD2<Float>(3.4, -4.4), [-3.4, -4.9], [4.9, 5.2], [-13.8, 1.6]].enumerated() {
            streetLamp(id: "lamp\(i)", at: p)
            // It is always a bit dark up here: the lamps start lit.
            if let lamp = interactives.last, let bulb = lamp.parts["bulb"] as? ModelEntity {
                lamp.isOn = true
                bulb.model?.materials = [UnlitMaterial(color: UIColor(hex: 0xFFE08A))]
            }
        }

        let rocks: [(SIMD2<Float>, Float)] = [
            ([-14.6, -1.6], 0.9), ([4.6, -14.2], 1.0), ([13.8, -10.2], 1.1), ([15.2, 6.6], 0.8),
            ([-1.8, 13.8], 0.9), ([-10.2, -13], 1.1), ([-14.2, 6.2], 0.7), ([3.6, 13.4], 0.6)
        ]
        for (p, s) in rocks { moonRock(at: p, size: s, solid: true) }
        // Outside the fence: more rocks, so the edge of the world is never seen.
        for i in 0..<26 {
            let a = Float(i) / 26 * 2 * .pi
            let r = 20.5 + Float((i * 7) % 6)
            moonRock(at: [r * sin(a), r * cos(a)], size: 0.9 + Float((i * 5) % 4) * 0.35, solid: false)
        }
        // Small flat craters, only to look at.
        let spots: [(SIMD2<Float>, Float)] = [
            ([-2.4, 0.4], 0.5), ([2.2, -1.8], 0.7), ([-6.2, 1.8], 0.8), ([6.2, 0.2], 0.4), ([-4.6, 10.8], 0.7),
            ([12.4, 6.2], 0.6), ([-12.6, 10.2], 0.6), ([1.2, 10.6], 0.6), ([8.2, -12.2], 0.9), ([-7.2, -11.4], 0.5)
        ]
        for (p, r) in spots {
            cylinder(h: 0.02, r: r, 0xBABFD1, at: [p.x, 0.0, p.y], in: root)
            cylinder(h: 0.02, r: r * 0.78, 0x8B91A9, at: [p.x, 0.004, p.y], in: root)
        }

        // Balls like little planets to kick, and moon rocks to carry. They fall slowly too.
        for (i, b) in [(SIMD2<Float>(-1.9, 1.2), UInt32(0xF2A65A)), ([1.9, 0.6], 0x6FB7F2), ([6.6, 7.0], 0xE48BB4)].enumerated() {
            let ball = makeBall(id: "planet\(i)", radius: 0.32, hex: b.1, kind: .kick, mass: 0.5)
            ball.entity.position = [b.0.x, 0.322, b.0.y]
            ball.home = ball.entity.transform
        }
        for i in 0..<5 {
            let a = Float(i) * 1.257
            let p = Self.craters[1].center + SIMD2<Float>(sin(a), cos(a)) * 0.8
            let rock = makeBall(id: "moonrock\(i)", radius: 0.17, hex: i % 2 == 0 ? 0xD9DCE8 : 0x9AA0B8, kind: .carry, mass: 0.2)
            for band in Array(rock.entity.children) { band.removeFromParent() }
            rock.entity.position = [p.x, 0.172, p.y]
            rock.home = rock.entity.transform
        }
    }

    // MARK: - Ground

    private func crater(_ c: Crater) {
        // The rim, as one smooth ring.
        var points: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], faces: [UInt32] = []
        let rings = 16, around = 56
        let from = c.radius - Self.craterInside, to = c.radius + Self.craterOutside
        for i in 0...rings {
            let d = from + (to - from) * Float(i) / Float(rings)
            let y = (i == 0 || i == rings) ? -0.01 : Self.rimHeight(c, d)
            let slope = (Self.rimHeight(c, d + 0.02) - Self.rimHeight(c, d - 0.02)) / 0.04
            for j in 0...around {
                let a = Float(j) / Float(around) * 2 * .pi
                points.append([d * sin(a), y, d * cos(a)])
                normals.append(simd_normalize([-slope * sin(a), 1, -slope * cos(a)]))
                if i < rings && j < around {
                    let k = UInt32(i * (around + 1) + j), n = UInt32(around + 1)
                    faces += [k, k + n, k + 1, k + 1, k + n, k + n + 1]
                }
            }
        }
        var d = MeshDescriptor(name: "rim")
        d.positions = MeshBuffers.Positions(points)
        d.normals = MeshBuffers.Normals(normals)
        d.primitives = .triangles(faces)
        if let mesh = try? MeshResource.generate(from: [d]) {
            let hex: UInt32 = 0xB6BBCD
            let rim = ModelEntity(mesh: mesh, materials: [Self.mat(hex)])
            rim.position = [c.center.x, 0, c.center.y]
            root.addChild(rim)
            grounds.append((entity: rim, hex: hex))
        }
        let floorHex: UInt32 = 0x878DA6
        let floor = cylinder(h: 0.02, r: c.radius - 0.45, floorHex, at: [c.center.x, 0.002, c.center.y], in: root)
        grounds.append((entity: floor, hex: floorHex))

        // The same slopes for balls and for taps: tilted slabs all round.
        let n = 20
        for i in 0..<n {
            let a = Float(i) / Float(n) * 2 * .pi
            for inside in [true, false] {
                let width = inside ? Self.craterInside : Self.craterOutside
                let tilt = atan(c.rim / width) * (inside ? -1 : 1)
                let turn = rotY(a) * rotX(tilt)
                let mid = c.radius + (inside ? -width : width) / 2
                let slab = Entity()
                slab.orientation = turn
                slab.position = SIMD3<Float>(c.center.x + mid * sin(a), c.rim / 2, c.center.y + mid * cos(a)) - turn.act([0, 0.15, 0])
                let reach = inside ? c.radius : c.radius + width
                let size = SIMD3<Float>(2 * reach * tan(.pi / Float(n)) + 0.02, 0.3, simd_length(SIMD2<Float>(width, c.rim)))
                Self.makeSolid(slab, .generateBox(size: size))
                tapTargets[ObjectIdentifier(slab)] = .ground
                root.addChild(slab)
            }
        }
    }

    private func moonRock(at p: SIMD2<Float>, size s: Float, solid: Bool) {
        let b = sphere(s, 0x9EA3B8, at: [p.x, s * 0.4, p.y], in: root)
        b.scale = [1.2, 0.85, 1.0]
        b.orientation = rotY(p.x * 1.7)
        let top = sphere(s * 0.55, 0xB0B5C8, at: [p.x + s * 0.4, s * 0.8, p.y - s * 0.2], in: root)
        top.scale = [1.1, 0.8, 1.0]
        guard solid else { return }
        Self.makeSolid(b, .generateSphere(radius: s))
        let i = addCircle(p, s * 1.05)
        obstacles[i].view = Obstacle.ViewBlock(crown: s * 1.1, crownBottom: 0, top: s * 1.3)
    }

    private func flag(at p: SIMD2<Float>) {
        cylinder(h: 2.2, r: 0.035, 0xE8ECF4, at: [p.x, 1.1, p.y], in: root, solid: true)
        box([0.95, 0.6, 0.03], 0x7FA8F5, at: [p.x + 0.5, 1.86, p.y], corner: 0.01, in: root)
        let dot = cylinder(h: 0.04, r: 0.17, 0xFFE08A, at: [p.x + 0.5, 1.86, p.y], rotation: rotX(.pi / 2), in: root)
        dot.name = "flagDot"
        addCircle(p, 0.12)
    }

    // MARK: - Bouncing

    /// A soft glowing mat in the big crater: three slow, high bounces.
    private func bouncer(at c: SIMD2<Float>) {
        let b = Interactive(id: "bouncer", kind: .bouncer, center: c)
        b.spots = [c + SIMD2<Float>(0, 0.25)]
        let ring = cylinder(h: 0.08, r: 1.15, 0x6D78B8, at: [c.x, 0.04, c.y], in: root)
        let mat = cylinder(h: 0.03, r: 0.98, 0x9FD8F5, at: [c.x, 0.085, c.y], in: root)
        let middle = cylinder(h: 0.03, r: 0.45, 0xFFE9A8, at: [c.x, 0.09, c.y], in: root)
        b.parts["mat"] = mat
        tappable([ring, mat, middle], .use(b))
        interactives.append(b)
    }

    // MARK: - Moon base

    /// A white dome with round windows. Walk straight in: the roof hides while he is inside.
    private func moonBase(at c: SIMD2<Float>, size r: Float) {
        let layout = Layout(origin: c, yaw: yawFacing(from: c, to: .zero))
        let g = group(layout)
        let white: UInt32 = 0xF1F3F8, trim: UInt32 = 0xC3CAE0, blue: UInt32 = 0x8C9BE8

        // Low walls all round, with a doorway toward the middle of the world.
        let n = 14
        for i in 0..<n {
            let a = angleDiff(Float(i) / Float(n) * 2 * .pi, 0)
            if abs(a) < 0.5 { continue }
            let w = box([1.25, 0.95, 0.28], i % 2 == 0 ? white : trim, at: [r * sin(a), 0.475, r * cos(a)], corner: 0.06, in: g, solid: true)
            w.orientation = rotY(a)
            addRect(layout.world([r * sin(a), r * cos(a)]), half: [0.66, 0.2], yaw: layout.yaw + a)
        }
        for side: Float in [-1, 1] {
            box([0.8, 0.95, 0.28], white, at: [side * 1.25, 0.475, r * 0.92], corner: 0.06, in: g, solid: true)
            addRect(layout.world([side * 1.25, r * 0.92]), half: [0.42, 0.18], yaw: layout.yaw)
            box([0.22, 0.95, 1.1], white, at: [side * 0.95, 0.475, r + 0.35], corner: 0.06, in: g, solid: true)
            addRect(layout.world([side * 0.95, r + 0.35]), half: [0.11, 0.6], yaw: layout.yaw)
        }

        let roof = Entity()
        g.addChild(roof)
        let round = r + 0.12   // the dome sits just inside the top of the wall
        let dome = sphere(round, white, at: [0, 0, 0], in: roof)
        dome.scale = [1, 0.86, 1]
        let tunnel = cylinder(h: 1.2, r: 1.1, trim, at: [0, 0.12, r + 0.35], rotation: rotX(.pi / 2), in: roof)
        let hoop = cylinder(h: 0.1, r: 1.17, blue, at: [0, 0.12, r + 0.92], rotation: rotX(.pi / 2), in: roof)
        let opening = cylinder(h: 0.02, r: 0.9, 0x3B4470, at: [0, 0.12, r + 0.975], rotation: rotX(.pi / 2), in: roof)
        // Warm light in the doorway and the windows, so it looks friendly.
        let warm = UnlitMaterial(color: UIColor(hex: 0xFFE3A6), applyPostProcessToneMap: false)
        let door = ModelEntity(mesh: .generateCylinder(height: 0.02, radius: 0.74), materials: [warm])
        door.position = [0, 0.12, r + 0.985]
        door.orientation = rotX(.pi / 2)
        roof.addChild(door)
        for a: Float in [-0.95, 0.95, -1.9, 1.9, .pi] {
            let out = rotY(a) * rotX(-0.5)
            let at = out.act([0, 0, 1]) * round * SIMD3<Float>(1, 0.86, 1)
            for (hex, size, lift) in [(blue, Float(0.42), Float(0.0)), (UInt32(0), 0.32, 0.03)] {
                let w = ModelEntity(mesh: .generateCylinder(height: 0.1, radius: size), materials: hex == 0 ? [warm] : [Self.mat(hex)])
                w.position = at + out.act([0, 0, lift])
                w.orientation = out * rotX(.pi / 2)
                roof.addChild(w)
            }
        }
        cylinder(h: 0.9, r: 0.03, trim, at: [0, round * 0.86 + 0.4, 0], in: roof)
        glow(0.09, 0xFF9DB8, at: [0, round * 0.86 + 0.88, 0], in: roof)
        let shell = [dome, tunnel, hoop, opening, door]
        tappable(shell, .ground)
        for e in shell { tapTargets[ObjectIdentifier(e)] = nil }

        var house = House(center: c, yaw: layout.yaw, halfX: r - 0.2, halfZ: r - 0.2, roof: roof, top: round * 0.86 + 0.3)
        house.annex = (center: SIMD2<Float>(0, r + 0.35), half: SIMD2<Float>(0.8, 0.8))
        house.entrance = layout.world([0, r + 1.6])
        houses.append(house)

        // Inside: a soft floor, a desk with lights that play, a bed to bounce on and a lamp.
        cylinder(h: 0.02, r: r - 0.15, 0xDDE2F0, at: [0, 0.012, 0], in: g)
        cylinder(h: 0.02, r: 1.0, 0xA9B4EE, at: [0, 0.018, 0.2], in: g)

        let desk = Interactive(id: "desk", kind: .desk, center: layout.world([0, -1.75]))
        desk.spots = [layout.world([0, -0.85])]
        var taps = [box([1.7, 0.6, 0.5], trim, at: [0, 0.3, -1.8], corner: 0.06, in: g, solid: true),
                    box([1.5, 0.6, 0.08], 0x3B4470, at: [0, 0.98, -1.98], corner: 0.04, in: g)]
        for (i, hex) in [UInt32(0xFF8FA3), 0xFFD45C, 0x9BE28A, 0x8ED3F5, 0xC9A8FF].enumerated() {
            let light = glow(0.11, hex, at: [-0.56 + Float(i) * 0.28, 0.98, -1.92], in: g)
            desk.parts["light\(i)"] = light
            taps.append(light)
            taps.append(box([0.2, 0.05, 0.2], hex, at: [-0.56 + Float(i) * 0.28, 0.62, -1.72], corner: 0.02, in: g))
        }
        addRect(layout.world([0, -1.8]), half: [0.85, 0.25], yaw: layout.yaw)
        tappable(taps, .use(desk))
        interactives.append(desk)

        let bed = Interactive(id: "moonbed", kind: .bed, center: layout.world([-1.6, 0.1]))
        bed.spots = [layout.world([-0.55, 0.1])]
        let parts = [box([0.95, 0.3, 1.6], blue, at: [-1.6, 0.15, 0.1], corner: 0.1, in: g, solid: true),
                     box([0.85, 0.12, 1.5], 0xFFFFFF, at: [-1.6, 0.36, 0.1], corner: 0.05, in: g, solid: true),
                     box([0.65, 0.12, 0.32], 0xFFE9A8, at: [-1.6, 0.46, -0.45], corner: 0.05, in: g)]
        let top = Entity()
        top.position = [-1.6, 0.43, 0.15]
        g.addChild(top)
        bed.seat = top
        addRect(bed.center, half: [0.48, 0.8], yaw: layout.yaw)
        tappable(parts, .use(bed))
        interactives.append(bed)

        let lamp = Interactive(id: "moonlamp", kind: .lamp, center: layout.world([1.7, 0.1]))
        lamp.spots = [layout.world([0.95, 0.1])]
        let foot = cylinder(h: 0.5, r: 0.2, trim, at: [1.7, 0.25, 0.1], in: g, solid: true)
        let bulb = sphere(0.2, 0xF2F2F2, at: [1.7, 0.68, 0.1], in: g)
        let light = PointLight()
        light.light.color = UIColor(hex: 0xFFD9A0)
        light.light.intensity = 12000
        light.light.attenuationRadius = 4.5
        light.position = [1.5, 1.1, 0.1]
        light.isEnabled = false
        g.addChild(light)
        lamp.parts["bulb"] = bulb
        lamp.light = light
        addCircle(lamp.center, 0.2)
        tappable([foot, bulb], .use(lamp))
        interactives.append(lamp)
    }

    // MARK: - Rocket

    /// Climb in and it rises slowly, waits up high for a while, and comes back down to its pad.
    private func rocket(at c: SIMD2<Float>) {
        let pad = cylinder(h: 0.05, r: 2.0, 0x7E86A6, at: [c.x, 0.02, c.y], in: root)
        cylinder(h: 0.05, r: 1.7, 0xFFE08A, at: [c.x, 0.026, c.y], in: root)
        cylinder(h: 0.05, r: 1.55, 0x7E86A6, at: [c.x, 0.032, c.y], in: root)

        let r = Interactive(id: "rocket", kind: .rocket, center: c)
        r.spots = [c + SIMD2<Float>(0, 1.75)]
        let ship = Entity()
        ship.position = [c.x, 0, c.y]
        root.addChild(ship)
        r.parts["ship"] = ship
        let white: UInt32 = 0xF4F5FA, red: UInt32 = 0xF07C82, blue: UInt32 = 0x7FA8F5
        var t = [
            cylinder(h: 0.8, r: 0.78, white, at: [0, 0.95, 0], in: ship),
            cylinder(h: 0.16, r: 0.8, red, at: [0, 0.8, 0], in: ship),
            cylinder(h: 0.08, r: 0.84, blue, at: [0, 1.38, 0], in: ship),
            cylinder(h: 0.3, r: 0.42, 0x6B7390, at: [0, 0.42, 0], in: ship),
            // The top, held up by the back wall, so he can look out all round.
            cylinder(h: 0.16, r: 0.84, blue, at: [0, 2.72, 0], in: ship),
            cone(h: 1.1, r: 0.8, red, at: [0, 3.34, 0], in: ship),
            sphere(0.1, 0xFFE08A, at: [0, 3.9, 0], in: ship)
        ]
        for a: Float in [-0.55, 0, 0.55] {
            let wall = box([0.48, 1.3, 0.08], white, at: [0.7 * sin(a + .pi), 2.03, 0.7 * cos(a + .pi)], corner: 0.03, in: ship)
            wall.orientation = rotY(a)
            t.append(wall)
        }
        for x: Float in [-0.62, 0.62] { t.append(cylinder(h: 1.3, r: 0.045, blue, at: [x, 2.03, 0.4], in: ship)) }
        for k in 0..<3 {
            let a = Float(k) / 3 * 2 * .pi + .pi
            let fin = box([0.1, 0.85, 0.6], red, at: [0.98 * sin(a), 0.5, 0.98 * cos(a)], corner: 0.04, in: ship)
            fin.orientation = rotY(a)
            t.append(fin)
        }
        // A soft warm glow under it while it flies. No fire, no smoke.
        let glows = Entity()
        glows.position = [0, 0.2, 0]
        glows.isEnabled = false
        ship.addChild(glows)
        for (i, hex) in [UInt32(0xFFE9A8), 0xFFD27A, 0xFFB98A].enumerated() {
            glow(0.3 - Float(i) * 0.07, hex, at: [0, -Float(i) * 0.3, 0], in: glows)
        }
        r.parts["glow"] = glows
        let seat = Entity()
        seat.position = [0, 1.42, 0.05]
        ship.addChild(seat)
        r.seat = seat
        let i = addCircle(c, 1.15)
        obstacles[i].view = Obstacle.ViewBlock(crown: 1.0, crownBottom: 0, top: 3.9)
        tappable(t + [pad], .use(r))
        interactives.append(r)
    }

    /// How high the rocket is, for `phase` from 0 (on its pad) to 1 (back on it).
    static func rocketHeight(_ phase: Float) -> Float {
        6.5 * smoothStep(min(phase, 1 - phase) / 0.36)
    }

    // MARK: - Dish and singing stones

    /// Tap: the dish looks up and plays a few notes; a moment later the Earth answers.
    private func dish(at c: SIMD2<Float>) {
        let d = Interactive(id: "dish", kind: .dish, center: c)
        d.standRadius = 1.7
        let post = cylinder(h: 1.3, r: 0.14, 0xC3CAE0, at: [c.x, 0.65, c.y], in: root, solid: true)
        let foot = cylinder(h: 0.16, r: 0.7, 0x8C93B0, at: [c.x, 0.08, c.y], in: root)
        let pivot = Entity()
        pivot.position = [c.x, 1.5, c.y]
        root.addChild(pivot)
        let tilt = Entity()
        pivot.addChild(tilt)
        let bowl = sphere(1.0, 0xF1F3F8, at: [0, 0, 0], in: tilt)
        bowl.scale = [1, 1, 0.22]
        let inner = sphere(0.84, 0xAEB9E4, at: [0, 0, 0.07], in: tilt)
        inner.scale = [1, 1, 0.2]
        let arm = cylinder(h: 0.7, r: 0.03, 0x8C93B0, at: [0, 0, 0.5], rotation: rotX(.pi / 2), in: tilt)
        let bulb = glow(0.11, 0xFFD45C, at: [0, 0, 0.88], in: tilt)
        d.parts["pivot"] = pivot
        d.parts["tilt"] = tilt
        d.parts["bulb"] = bulb
        let i = addCircle(c, 0.75)
        obstacles[i].view = Obstacle.ViewBlock(crown: 0.95, crownBottom: 0.8, top: 2.5)
        tappable([post, foot, bowl, inner, arm, bulb], .use(d))
        interactives.append(d)
    }

    /// A row of stones on the way to the moon base: each plays its own soft bell note.
    private func singingStones() {
        let colors: [UInt32] = [0xF7A8B8, 0xFBD98B, 0xA9E3A0, 0x8FD6E8, 0x9FB2F5, 0xD0A9F0]
        for (i, hex) in colors.enumerated() {
            let k = Float(i)
            let pad = NotePad(center: [-1.6 - k * 0.92, -1.5 - k * 0.5 + 0.35 * sin(k * 1.2)], radius: 0.5, isFlower: true, note: i + 2, hex: hex)
            let base = cylinder(h: 0.07, r: 0.45, 0x868CA6, at: [0, 0.04, 0], in: pad.entity)
            let top = cylinder(h: 0.02, r: 0.36, hex, at: [0, 0.08, 0], in: pad.entity)
            add(pad, taps: [base, top])
            let light = ModelEntity(mesh: .generateCylinder(height: 0.02, radius: 0.4), materials: [Self.bright(hex)])
            light.position = [0, 0.085, 0]
            pad.shine.addChild(light)
        }
    }
}

// MARK: - Using the things on the Moon

extension WorldCoordinator {
    func useMoonThing(_ t: Interactive) {
        switch t.kind {
        case .rocket:
            getOn(t)
        case .bouncer:
            bounceHigh(on: t)
        case .desk:
            // One more note of a small tune with every tap.
            let tune = [0, 2, 4, 5, 7, 5, 4, 2]
            t.phase = Float((Int(t.phase) + 1) % tune.count)
            t.time = 0
            WorldSounds.shared.note(tune[(Int(t.phase) + tune.count - 1) % tune.count], bell: true)
        case .dish:
            guard t.time > 3.4 else { return }
            t.time = 0
            for (k, n) in [2, 4, 7].enumerated() {
                after(0.1 + Float(k) * 0.3) { WorldSounds.shared.note(n, bell: false) }
            }
            for (k, n) in [7, 9].enumerated() {
                after(2.0 + Float(k) * 0.4) { WorldSounds.shared.note(n, bell: true) }
            }
        default: break
        }
    }

    /// Three slow bounces, each a bit higher, with a note for each.
    private func bounceHigh(on t: Interactive) {
        let c = SIMD3<Float>(t.center.x, 0.1, t.center.y)
        let out = village.clampToWorld(t.center + SIMD2<Float>(0, 1.7))
        let yaw = me.yaw
        var keys: [Walker.Key] = []
        var at: Float = 0.1
        for (k, height) in [Float(0.9), 1.5, 2.1].enumerated() {
            let time = 1.15 + Float(k) * 0.25
            keys.append(Walker.Key(position: c, yaw: yaw, duration: time, hop: height, linear: true))
            after(at) { [weak t] in
                t?.time = 0
                WorldSounds.shared.note(k * 2, bell: false)
            }
            at += time
        }
        keys.append(Walker.Key(position: [out.x, 0.02, out.y], yaw: yaw, duration: 0.8, hop: 0.5, linear: true))
        me.run(keys)
        friendsCopy(.jump)
    }

    /// A tap while the rocket is up: it turns round and comes down softly, never a fall.
    func bringDown(_ rocket: Interactive) {
        rocket.phase = max(rocket.phase, 1 - rocket.phase)
        rocket.value = rocket.phase
    }

    func updateMoonThing(_ t: Interactive, _ dt: Float) {
        switch t.kind {
        case .rocket:
            let riding = me.ride?.thing === t && !me.isBusy
            if riding || t.phase > 0 {
                t.phase += dt / 17
                // Notes go up on the way up and down on the way down.
                for (k, n) in [0, 2, 4, 5, 7].enumerated() {
                    let up = 0.02 + Float(k) * 0.06, down = 1 - 0.05 - Float(k) * 0.06
                    if (t.value < up && t.phase >= up) || (t.value < down && t.phase >= down) {
                        WorldSounds.shared.note(n, bell: true)
                    }
                }
                t.value = t.phase
                if t.phase >= 1 {
                    t.phase = 0
                    t.value = 0
                    if me.ride?.thing === t { getOff() }
                }
            }
            let up = t.phase > 0
            t.parts["ship"]?.position.y = up ? Village.rocketHeight(t.phase) : 0
            if let g = t.parts["glow"] {
                if g.isEnabled != up { g.isEnabled = up }
                if up { g.scale = SIMD3<Float>(repeating: 1 + 0.08 * sin(clock * 4)) }
            }
        case .bouncer:
            // The mat gives a little at each landing.
            let k: Float = t.time < 0.5 ? sin(.pi * t.time / 0.5) : 0
            t.parts["mat"]?.scale = [1 + 0.05 * k, 1, 1 + 0.05 * k]
        case .desk:
            let last = (Int(t.phase) + 4) % 5
            for i in 0..<5 {
                let on: Float = i == last && t.time < 0.8 ? sin(.pi * t.time / 0.8) : 0
                t.parts["light\(i)"]?.scale = SIMD3<Float>(repeating: 1 + 0.45 * on)
            }
        case .dish:
            t.value = ease(t.value, t.time < 3.4 ? 1 : 0, dt * 1.6)
            t.parts["pivot"]?.orientation = rotY(0.5 + 0.12 * sin(clock * 0.25) + (.pi - 0.5) * t.value)
            t.parts["tilt"]?.orientation = rotX(-0.55 - 0.1 * t.value)
            t.parts["bulb"]?.scale = SIMD3<Float>(repeating: 1 + 0.35 * t.value * (0.5 + 0.5 * sin(t.time * 6)))
        default: break
        }
    }
}
