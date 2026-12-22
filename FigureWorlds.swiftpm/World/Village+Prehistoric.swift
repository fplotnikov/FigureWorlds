import RealityKit
import UIKit

/// Dino Valley: warm rocky ground with boulders, palm trees, ferns and bushes, three open caves
/// to wander into (softly lit by glowing crystals, no doors), and a volcano far behind the fence
/// with a warm glow and a slow, gentle smoke plume. The volcano is only scenery: nothing erupts,
/// nothing hurts. A friendly Triceratops wanders about (WorldView.updateWanderer).
/// Everything is built in code from simple shapes, like the other places.
extension Village {
    static let volcanoCenter = SIMD2<Float>(6, -95)
    /// The volcano is built at full size, then shrunk, so its peak and smoke stay in view.
    static let volcanoScale: Float = 0.5

    func buildPrehistoric() {
        start = SIMD2<Float>(0, 3.3)

        // A sandy clearing in the middle and a few paths of pale earth.
        cylinder(h: 0.03, r: 3.6, 0xD2BB8E, at: [0, 0.012, 0], in: root)
        path(from: [0, -4], to: [-8.5, -6.5], width: 1.6, color: 0xB59C74)
        path(from: [0, -4], to: [8.5, -8.5], width: 1.6, color: 0xB59C74)
        path(from: [3, 2], to: [10.5, 6.5], width: 1.6, color: 0xB59C74)

        // Three caves, their open doorways facing the clearing.
        cave(at: [-11.5, -7.5], doorToward: [0, 0], size: 2.4)
        cave(at: [11, -10.5], doorToward: [0, 0], size: 2.2)
        cave(at: [12.5, 8], doorToward: [0, 0], size: 2.0)

        // Boulders and rock piles (they block the way, like trees do elsewhere).
        let boulders: [(SIMD2<Float>, Float)] = [
            ([-5, 7.5], 1.0), ([-6.2, 8.4], 0.6), ([6.5, -2.5], 0.9), ([-13.5, 3], 1.2),
            ([-3.5, -12.5], 1.1), ([3, -14.5], 0.8), ([14.5, -2], 1.0), ([-9, 12.5], 0.9),
            ([5.5, 13.5], 1.1), ([-15, -2.5], 0.7)
        ]
        for (p, s) in boulders { boulder(at: p, size: s) }

        // Palms, ferns and bushes.
        let palms: [(SIMD2<Float>, Float)] = [
            ([-7.5, 2], 1.0), ([7.5, 3.5], 1.1), ([-2.5, 10.5], 0.95), ([9, -3.5], 0.9),
            ([-14.5, 8.5], 1.1), ([2.5, -9.5], 1.0), ([15, 3.5], 0.95), ([-6, -14], 1.05)
        ]
        for (p, s) in palms { palm(at: p, size: s, solid: true) }
        let ferns: [SIMD2<Float>] = [
            [-4, 4.5], [4.2, 5.5], [-8.6, 1], [8.2, 4.8], [-3.2, 11.5], [10, -2.5], [-12.8, 9.5],
            [1.6, -8.8], [-5, -13], [14, 4.8], [-9.5, -3.5], [6.5, 9], [-1, -6.5], [12.6, -6]
        ]
        for (i, p) in ferns.enumerated() {
            if i % 2 == 0 { fern(at: p) } else { bush(at: p) }
        }

        buildRidingDino(at: [-3.6, -2.6], yaw: 2.3)

        // Palms and pines outside the fence, then the volcano far away.
        ringOfPalms()
        buildVolcano()
    }

    // MARK: - Caves

    /// A round cave of rock with one wide doorway. Walk straight in: the roof hides while the
    /// animal is inside (like the igloo), and glowing crystals light it softly.
    private func cave(at c: SIMD2<Float>, doorToward target: SIMD2<Float>, size r: Float) {
        let toTarget = simd_normalize(target - c)
        let doorAngle = atan2(toTarget.y, toTarget.x)
        let rock: UInt32 = 0x9C8B78, rockDark: UInt32 = 0x85745F

        // A ring of rough rocks with a gap for the doorway.
        let n = 12
        for i in 0..<n {
            let a = doorAngle + Float(i) / Float(n) * 2 * .pi
            if abs(angleDiff(a, doorAngle)) < 0.55 { continue }
            let p = c + SIMD2<Float>(cos(a), sin(a)) * r
            let s = 0.55 + Float((i * 5) % 3) * 0.08
            let block = sphere(s, i % 2 == 0 ? rock : rockDark, at: [p.x, s * 0.55, p.y], in: root)
            block.scale = [1.25, 1.0, 1.0]
            block.orientation = rotY(-(a + .pi / 2))
            Self.makeSolid(block, .generateSphere(radius: s))
            let tangent = -(a + .pi / 2)
            addRect(p, half: [0.75, 0.38], yaw: tangent)
        }

        // The roof: a big rocky dome and an arch over the doorway, with a dark opening.
        let roof = Entity()
        root.addChild(roof)
        let dome = sphere(r + 0.35, rock, at: [c.x, 0, c.y], in: roof)
        dome.scale = [1, 0.85, 1]
        let bump = sphere((r + 0.35) * 0.55, rockDark, at: [c.x - 0.4, (r + 0.35) * 0.62, c.y + 0.3], in: roof)
        bump.scale = [1.2, 0.7, 1.0]
        let dir = SIMD2<Float>(cos(doorAngle), sin(doorAngle))
        let doorP = c + dir * (r + 0.2)
        let arch = cylinder(h: 1.0, r: 1.0, rockDark, at: [doorP.x, 0.15, doorP.y],
                            rotation: rotY(-doorAngle) * rotZ(.pi / 2), in: roof)
        arch.scale = [1, 1, 1.1]
        let opening = cylinder(h: 0.02, r: 0.72, 0x3A2E28, at: [doorP.x + dir.x * 0.52, 0.15, doorP.y + dir.y * 0.52],
                               rotation: rotY(-doorAngle) * rotZ(.pi / 2), in: roof)
        opening.scale = [1, 1, 1.15]
        // A warm glow just inside the doorway, so it is easy to spot and feels welcoming.
        let glowMat = UnlitMaterial(color: UIColor(hex: 0xFFC77A), applyPostProcessToneMap: false)
        let glow = ModelEntity(mesh: .generateCylinder(height: 0.02, radius: 0.5), materials: [glowMat])
        glow.position = [doorP.x + dir.x * 0.54, 0.15, doorP.y + dir.y * 0.54]
        glow.orientation = rotY(-doorAngle) * rotZ(.pi / 2)
        glow.scale = [1, 1, 1.15]
        roof.addChild(glow)
        tappable([dome, bump, arch, opening], .ground)
        for e in [dome, bump, arch, opening] { tapTargets[ObjectIdentifier(e)] = nil }

        var house = House(center: c, yaw: -doorAngle, halfX: r - 0.2, halfZ: r - 0.2, roof: roof, top: (r + 0.35) * 0.85 + 0.3)
        house.annex = (center: SIMD2<Float>(r + 0.3, 0), half: SIMD2<Float>(0.7, 0.75))
        house.entrance = c + dir * (r + 1.4)
        houses.append(house)

        // Inside: a soft sandy floor and glowing crystals (no lamps to switch, always gently lit).
        cylinder(h: 0.02, r: r - 0.3, 0xCDB892, at: [c.x, 0.012, c.y], in: root)
        let crystalColors: [UInt32] = [0x9FE3FF, 0xFFD38A, 0xC9A8FF]
        for k in 0..<5 {
            let a = doorAngle + .pi + (Float(k) - 2) * 0.45
            let p = c + SIMD2<Float>(cos(a), sin(a)) * (r - 0.55)
            let mat = UnlitMaterial(color: UIColor(hex: crystalColors[k % 3]), applyPostProcessToneMap: false)
            let h: Float = 0.35 + Float(k % 3) * 0.12
            let crystal = ModelEntity(mesh: .generateCone(height: h, radius: 0.09), materials: [mat])
            crystal.position = [p.x, h / 2, p.y]
            crystal.orientation = rotZ(Float(k % 2 == 0 ? 1 : -1) * 0.18)
            root.addChild(crystal)
        }
    }

    // MARK: - Rocks and plants

    private func boulder(at p: SIMD2<Float>, size s: Float) {
        let b = sphere(s, 0xA08F7A, at: [p.x, s * 0.5, p.y], in: root)
        b.scale = [1.2, 0.9, 1.05]
        b.orientation = rotY(p.x * 1.7)
        let top = sphere(s * 0.55, 0x8E7D69, at: [p.x + s * 0.35, s * 1.05, p.y - s * 0.2], in: root)
        top.scale = [1.1, 0.75, 1.0]
        Self.makeSolid(b, .generateSphere(radius: s))
        let i = addCircle(p, s * 1.05)
        obstacles[i].view = Obstacle.ViewBlock(crown: s * 1.1, crownBottom: 0, top: s * 1.5)
    }

    /// A palm: a gently curved trunk of rings and a crown of long leaves.
    func palm(at p: SIMD2<Float>, size s: Float, solid: Bool) {
        let g = Entity()
        g.position = [p.x, 0, p.y]
        g.orientation = rotY(p.y * 2.3)
        root.addChild(g)
        var top = SIMD3<Float>(0, 0, 0)
        for k in 0..<6 {
            let y = (Float(k) * 0.55 + 0.27) * s
            let lean = Float(k) * Float(k) * 0.012 * s
            let ring = cylinder(h: 0.58 * s, r: (0.2 - Float(k) * 0.012) * s, k % 2 == 0 ? 0x9A7350 : 0x8A6544,
                                at: [lean, y, 0], rotation: rotZ(-Float(k) * 0.02), in: g)
            if k == 0 && solid { Self.makeSolid(ring, .generateBox(size: [0.4 * s, 3.3 * s, 0.4 * s])) }
            top = [lean, y + 0.3 * s, 0]
        }
        sphere(0.2 * s, 0x6B4A2E, at: top, in: g)
        for k in 0..<7 {
            let a = Float(k) / 7 * 2 * .pi
            let leaf = Entity()
            leaf.position = top
            leaf.orientation = rotY(a) * rotZ(-0.2)
            g.addChild(leaf)
            let blade = box([1.5 * s, 0.05 * s, 0.38 * s], k % 2 == 0 ? 0x4FA957 : 0x5DBA62,
                            at: [0.72 * s, -0.12 * s, 0], corner: 0.02, in: leaf)
            blade.orientation = rotZ(-0.45)
        }
        if solid {
            let i = addCircle(p, 0.3 * s)
            obstacles[i].view = Obstacle.ViewBlock(crown: 1.6 * s, crownBottom: 2.6 * s, top: 3.9 * s)
        }
    }

    private func fern(at p: SIMD2<Float>) {
        let g = Entity()
        g.position = [p.x, 0, p.y]
        g.orientation = rotY(p.x * 3.1)
        root.addChild(g)
        for k in 0..<6 {
            let frond = Entity()
            frond.orientation = rotY(Float(k) / 6 * 2 * .pi) * rotZ(0.55)
            g.addChild(frond)
            let f = box([0.75, 0.03, 0.2], k % 2 == 0 ? 0x3E9A4E : 0x52AD5A, at: [0.34, 0.05, 0], corner: 0.01, in: frond)
            f.orientation = rotZ(-0.2)
        }
    }

    private func bush(at p: SIMD2<Float>) {
        sphere(0.55, 0x4E9E50, at: [p.x, 0.35, p.y], in: root)
        sphere(0.42, 0x5CB15A, at: [p.x + 0.4, 0.3, p.y + 0.2], in: root)
        sphere(0.38, 0x46924A, at: [p.x - 0.35, 0.28, p.y - 0.15], in: root)
    }

    /// Palms and round trees outside the fence, so the edge of the world is never seen.
    private func ringOfPalms() {
        var seed: UInt32 = 17
        func rnd() -> Float {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Float(seed >> 8) / Float(1 << 24)
        }
        for i in 0..<30 {
            let a = Float(i) / 30 * 2 * .pi + rnd() * 0.12
            // Leave the view to the volcano open.
            if abs(angleDiff(a, .pi + 0.11)) < 0.28 { continue }
            let r = 20 + rnd() * 5
            let p = SIMD2<Float>(r * sin(a), r * cos(a))
            if i % 2 == 0 { palm(at: p, size: 1.1 + rnd() * 0.4, solid: false) } else { tree(at: p, size: 0.9 + rnd() * 0.4, solid: false) }
        }
    }

    // MARK: - The volcano (scenery only)

    private func buildVolcano() {
        let c = Self.volcanoCenter
        let v = Entity()
        v.position = [c.x, 0, c.y]
        v.scale = [Self.volcanoScale, Self.volcanoScale * 0.42, Self.volcanoScale]   // low and wide, so it fits under the sky
        root.addChild(v)
        let base = cone(h: 26, r: 17, 0x7A6455, at: [0, 11.5, 0], in: v)
        base.scale = [1, 1, 0.85]
        cone(h: 13, r: 11, 0x6A5649, at: [-12, 4.5, 3], in: v)
        // The flat top with a warm glow (unlit, so it shines without lighting anything up).
        // a crater rim caps the cone's point
        cylinder(h: 4, r: 3.6, 0x5E4A3E, at: [0, 22.5, 0], in: v)
        let glowMat = UnlitMaterial(color: UIColor(hex: 0xFF9A4A), applyPostProcessToneMap: false)
        let glow = ModelEntity(mesh: .generateCylinder(height: 0.2, radius: 2.6), materials: [glowMat])
        glow.position = [0, 24.6, 0]
        v.addChild(glow)
        let rimMat = UnlitMaterial(color: UIColor(hex: 0xFFC78A), applyPostProcessToneMap: false)
        let rim = ModelEntity(mesh: .generateCylinder(height: 0.12, radius: 3.0), materials: [rimMat])
        rim.position = [0, 24.53, 0]
        v.addChild(rim)
        // a warm glowing band round the crater's lip, seen from the side
        let lip = ModelEntity(mesh: .generateCylinder(height: 2.6, radius: 3.75), materials: [glowMat])
        lip.position = [0, 23.4, 0]
        v.addChild(lip)

        // The smoke has its own, evenly scaled holder (so the puffs stay round), sitting on the crater.
        let k: Float = 0.3
        let smoke = Entity()
        smoke.scale = SIMD3<Float>(repeating: k)
        smoke.position = [c.x, 24.6 * Self.volcanoScale * 0.42 - 25.5 * k, c.y]
        root.addChild(smoke)

        // A slow, soft smoke plume: grey puffs drift up, grow and fade, then start again.
        var puffs: [Entity] = []
        let puffMesh = MeshResource.generateSphere(radius: 1.0)
        for i in 0..<9 {
            var m = UnlitMaterial(color: UIColor(hex: i % 2 == 0 ? 0xB3ABA4 : 0xA29993))
            m.blending = .transparent(opacity: .init(floatLiteral: 0.7))
            let puff = ModelEntity(mesh: puffMesh, materials: [m])
            smoke.addChild(puff)
            puffs.append(puff)
        }
        ambient["smoke"] = puffs
    }

    /// Called from updateAmbient: the smoke drifts up and sideways with the breeze.
    func updateSmoke(_ t: Float) {
        guard let puffs = ambient["smoke"] else { return }
        let n = Float(puffs.count)
        for (i, puff) in puffs.enumerated() {
            let u = (t / 14 + Float(i) / n).truncatingRemainder(dividingBy: 1)
            let y = 25.5 + u * 7
            let drift = u * u * 6
            puff.position = [drift + 0.6 * sin(t * 0.3 + Float(i)), y, 0.5 * cos(t * 0.25 + Float(i))]
            let s = 1.6 + u * 2.6
            puff.scale = SIMD3<Float>(repeating: s)
            if var m = (puff as? ModelEntity)?.model?.materials.first as? UnlitMaterial {
                m.blending = .transparent(opacity: .init(floatLiteral: 0.65 * (1 - u)))
                (puff as? ModelEntity)?.model?.materials = [m]
            }
        }
    }
}
