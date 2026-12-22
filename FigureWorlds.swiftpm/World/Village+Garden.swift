import RealityKit
import UIKit

/// One flower or stone in the musical garden: it plays its own soft note when stepped on.
@MainActor
final class NotePad {
    let center: SIMD2<Float>
    let radius: Float
    /// Flowers sound like small bells, stones like a marimba.
    let isFlower: Bool
    /// Which note, from low to high. The scale has no two notes that clash, so any path sounds nice.
    let note: Int
    let hex: UInt32
    let entity = Entity()
    /// The bright top that shows while it sounds.
    let shine = Entity()
    var time: Float = 100
    var inside = Set<ObjectIdentifier>()

    init(center: SIMD2<Float>, radius: Float, isFlower: Bool, note: Int, hex: UInt32) {
        self.center = center
        self.radius = radius
        self.isFlower = isFlower
        self.note = note
        self.hex = hex
    }

    func update(_ dt: Float) {
        time += dt
        let k = time < 0.9 ? sin(.pi * min(1, time / 0.9)) : 0
        entity.scale = isFlower ? SIMD3<Float>(1 + 0.16 * k, 1 + 0.5 * k, 1 + 0.16 * k) : SIMD3<Float>(1 + 0.06 * k, 1, 1 + 0.06 * k)
        entity.position.y = isFlower ? 0 : -0.035 * k
        let on = time < 0.75
        if shine.isEnabled != on { shine.isEnabled = on }
    }
}

/// The Musical Garden in the Cozy Village, west of the square: a ring of colored stones to walk
/// round, with big flat flowers inside.
extension Village {
    static let gardenCenter = SIMD2<Float>(-11.6, -1.9)

    func pad(at p: SIMD2<Float>) -> NotePad? {
        pads.first { simd_distance($0.center, p) < $0.radius }
    }

    func buildGarden(at c: SIMD2<Float>) {
        cylinder(h: 0.02, r: 3.05, 0xB4DF92, at: [c.x, 0.008, c.y], in: root)
        path(from: [-5.9, 0.2], to: [c.x + 2.9, c.y + 0.55], width: 1.2)

        // Stones: a ring, low notes to high ones, in rainbow order.
        let stones: [UInt32] = [0xF28B82, 0xF9B27C, 0xFBD96B, 0xA8DB8F, 0x7FD8C4, 0x86C5F4, 0xA9A6F0, 0xE3A3E0]
        for (i, hex) in stones.enumerated() {
            let a = Float(i) / Float(stones.count) * 2 * .pi + .pi / 2 + 0.39
            let p = c + SIMD2<Float>(sin(a), cos(a)) * 2.25
            let pad = NotePad(center: p, radius: 0.55, isFlower: false, note: i, hex: hex)
            let base = cylinder(h: 0.07, r: 0.5, 0xCFC8BC, at: [0, 0.04, 0], in: pad.entity)
            let top = cylinder(h: 0.02, r: 0.4, hex, at: [0, 0.08, 0], in: pad.entity)
            add(pad, taps: [base, top])
            let light = ModelEntity(mesh: .generateCylinder(height: 0.02, radius: 0.44), materials: [Self.bright(hex)])
            light.position = [0, 0.085, 0]
            pad.shine.addChild(light)
        }

        // Flowers inside the ring, a little higher.
        let flowers: [UInt32] = [0xFF9DB8, 0xFFD45C, 0xC9A0F0, 0x8FCBFF, 0xFFB38A]
        for (i, hex) in flowers.enumerated() {
            let a = Float(i) / Float(flowers.count) * 2 * .pi
            let p = c + SIMD2<Float>(sin(a), cos(a)) * 0.98
            let pad = NotePad(center: p, radius: 0.5, isFlower: true, note: i + 5, hex: hex)
            var taps: [ModelEntity] = []
            for k in 0..<6 {
                let b = Float(k) / 6 * 2 * .pi
                let petal = sphere(0.2, hex, at: [0.27 * sin(b), 0.045, 0.27 * cos(b)], in: pad.entity)
                petal.scale = [1, 0.25, 1]
                taps.append(petal)
                let light = ModelEntity(mesh: .generateSphere(radius: 0.21), materials: [Self.bright(hex)])
                light.position = petal.position
                light.scale = [1, 0.27, 1]
                pad.shine.addChild(light)
            }
            let middle = sphere(0.17, 0xFFF1B8, at: [0, 0.05, 0], in: pad.entity)
            middle.scale = [1, 0.45, 1]
            taps.append(middle)
            add(pad, taps: taps)
        }

        // Little daisies round the edge, only to look at.
        for i in 0..<16 {
            let a = Float(i) / 16 * 2 * .pi
            let p = c + SIMD2<Float>(sin(a), cos(a)) * 2.95
            cylinder(h: 0.16, r: 0.012, 0x6FAF4E, at: [p.x, 0.08, p.y], in: root)
            sphere(0.055, i % 2 == 0 ? 0xFFFFFF : 0xFFE08A, at: [p.x, 0.17, p.y], in: root)
        }
    }

    private static func bright(_ hex: UInt32) -> UnlitMaterial {
        // Halfway to white, so it lights up softly.
        let c = UIColor(hex: hex)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        let light = UIColor(red: (r + 1) / 2, green: (g + 1) / 2, blue: (b + 1) / 2, alpha: 1)
        return UnlitMaterial(color: light, applyPostProcessToneMap: false)
    }

    private func add(_ pad: NotePad, taps: [ModelEntity]) {
        pad.entity.position = [pad.center.x, 0, pad.center.y]
        pad.shine.isEnabled = false
        pad.entity.addChild(pad.shine)
        root.addChild(pad.entity)
        tappable(taps, .pad(pad))
        pads.append(pad)
    }
}
