import RealityKit
import SwiftUI
import UIKit

/// What he picked with the sky button: sun, sunset, stars, rain, snow or a rainbow.
/// Every place has one it starts with; the choice is remembered for each place.
enum SkyMood: String, CaseIterable, Identifiable {
    case day, sunset, stars, rain, snow, rainbow
    var id: String { rawValue }

    /// The picture on the button (no text to read).
    var emoji: String {
        switch self {
        case .day: "☀️"
        case .sunset: "🌅"
        case .stars: "🌙"
        case .rain: "🌧️"
        case .snow: "❄️"
        case .rainbow: "🌈"
        }
    }

    var name: String {
        switch self {
        case .day: "Sunny day"
        case .sunset: "Sunset"
        case .stars: "Night with stars"
        case .rain: "Rain"
        case .snow: "Snow"
        case .rainbow: "Rainbow"
        }
    }

    /// Something to look at up there: the camera tips up a little when one of these is picked.
    var showsSky: Bool { self == .sunset || self == .stars || self == .rainbow }

    static func key(for scene: SceneKind) -> String { "figureWorlds.\(scene.rawValue).sky" }

    static func saved(for scene: SceneKind) -> SkyMood {
        SkyMood(rawValue: UserDefaults.standard.string(forKey: key(for: scene)) ?? "") ?? scene.usualMood
    }
}

extension SceneKind {
    /// How the place looks when he has not picked anything.
    var usualMood: SkyMood {
        switch self {
        case .snow: .snow
        case .carnival, .moon: .stars
        default: .day
        }
    }
}

/// The sky and the weather. Every change fades in slowly (about three seconds). Rain is soft
/// drops and puddles, never thunder or lightning, and the night stays light enough to see by.
@MainActor
final class WorldSky {
    let sun = DirectionalLight()
    let fill = DirectionalLight()
    /// Sunset colors, stars, the moon and the rainbow. They stay around the camera, so they always
    /// look far away.
    let far = Entity()
    /// Raindrops and snowflakes, near the animal.
    let near = Entity()

    private struct Light {
        var sky: SIMD3<Float>
        var sun: Float
        var sunColor = SIMD3<Float>(1, 1, 1)
        var fill: Float
        var fillColor = SIMD3<Float>(1, 1, 1)
        /// Dims (below 0) the soft light that comes from everywhere.
        var glow: Float = 0
        var from = SIMD3<Float>(7, 14, 9)

        func mixed(_ b: Light, _ k: Float) -> Light {
            func m(_ x: Float, _ y: Float) -> Float { x + (y - x) * k }
            func m3(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> SIMD3<Float> { x + (y - x) * k }
            return Light(sky: m3(sky, b.sky), sun: m(sun, b.sun), sunColor: m3(sunColor, b.sunColor),
                         fill: m(fill, b.fill), fillColor: m3(fillColor, b.fillColor),
                         glow: m(glow, b.glow), from: m3(from, b.from))
        }
    }

    private(set) var mood: SkyMood = .day
    private var scene: SceneKind = .village
    private var start = Light(sky: .one, sun: 0, fill: 0)
    private var shown = Light(sky: .one, sun: 0, fill: 0)
    private var goal = Light(sky: .one, sun: 0, fill: 0)
    private var fade: Float = 1
    private var clock: Float = 0

    /// How much of each thing shows now, 0...1.
    private var sunsetAmount: Float = 0
    private var starsAmount: Float = 0
    private var rainbowAmount: Float = 0
    private(set) var rainAmount: Float = 0
    private(set) var snowAmount: Float = 0
    /// 0 above the water, 1 below it (the beach).
    private var under: Float = 0
    private var shownGround: Float = -1
    private var painted: (sky: SIMD3<Float>, glow: Float)?

    private lazy var sunset = makeSunset()
    private lazy var stars = makeStars()
    private lazy var rainbow = makeRainbow()
    private lazy var haze = makeHaze()
    /// In the night sky: the moon, or the Earth when he is on the Moon.
    private let moon = Entity()
    private lazy var earth = makeEarth()
    private var drops: [ModelEntity] = []
    private var flakes: [ModelEntity] = []

    init() {
        sun.shadow = DirectionalLightComponent.Shadow(maximumDistance: 22, depthBias: 3)
        fill.look(at: .zero, from: [-8, 6, -10], relativeTo: nil)
    }

    // MARK: - Choosing

    /// `facing`: the way the camera looks, so the moon, the sun or the rainbow is right there.
    func set(_ mood: SkyMood, in scene: SceneKind, facing: Float, instant: Bool) {
        self.mood = mood
        self.scene = scene
        if mood == .stars {
            let onMoon = scene == .moon
            if onMoon && earth.parent == nil { stars.addChild(earth) }
            if earth.parent != nil { earth.isEnabled = onMoon }
            moon.isEnabled = !onMoon
        }
        start = shown
        goal = Self.light(mood, scene)
        fade = instant ? 1 : 0
        switch mood {
        case .sunset: sunset.orientation = rotY(facing)
        case .stars: stars.orientation = rotY(facing)
        case .rainbow: rainbow.orientation = rotY(facing)
        default: break
        }
        if instant {
            shown = goal
            sunsetAmount = mood == .sunset ? 1 : 0
            starsAmount = mood == .stars ? 1 : 0
            rainbowAmount = mood == .rainbow ? 1 : 0
            rainAmount = mood == .rain ? 1 : 0
            snowAmount = mood == .snow ? 1 : 0
            under = 0
        }
        shownGround = -1
        painted = nil
    }

    private static func rgb(_ hex: UInt32) -> SIMD3<Float> {
        SIMD3<Float>(Float((hex >> 16) & 0xFF), Float((hex >> 8) & 0xFF), Float(hex & 0xFF)) / 255
    }

    private static func color(_ c: SIMD3<Float>) -> UIColor {
        UIColor(red: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: 1)
    }

    private static func light(_ mood: SkyMood, _ scene: SceneKind) -> Light {
        var l: Light
        switch mood {
        case .day:
            l = Light(sky: rgb(scene.usualMood == .day ? scene.sky : 0xBFE6FF), sun: 3200, fill: 900)
        case .sunset:
            l = Light(sky: rgb(0xFFC9A0), sun: 2500, sunColor: rgb(0xFFB47A), fill: 800, fillColor: rgb(0xFFC4D0), glow: -0.35, from: [12, 8, 7])
        case .stars:
            l = Light(sky: rgb(0x2B3263), sun: 1100, sunColor: rgb(0xC9D4FF), fill: 750, fillColor: rgb(0xA9B8FF), glow: -1.1)
        case .rain:
            l = Light(sky: rgb(0xB9C9D6), sun: 1700, fill: 900, glow: -0.2)
        case .snow:
            l = Light(sky: rgb(0xDCEAF6), sun: 2300, fill: 600)
        case .rainbow:
            l = Light(sky: rgb(0xA9DAFA), sun: 3200, fill: 900)
        }
        // White snow needs a softer sun and less fill light, or the shadows wash out.
        if scene == .snow {
            l.sun *= 0.66
            l.fill = min(l.fill, 400)
            if mood == .snow { l.sun = 2100; l.fill = 350 }
        }
        // The carnival evening: a soft moonlit fill; the lamps, bulbs and signs do the rest.
        if scene == .carnival && mood == .stars {
            l = Light(sky: rgb(0x2B3263), sun: 1500, fill: 700, fillColor: rgb(0xA9B8FF))
        }
        // The Moon: a clear bright light on the grey ground, under a dark sky.
        if scene == .moon && mood == .stars {
            l = Light(sky: rgb(0x1E2450), sun: 2300, sunColor: rgb(0xFFF6E6), fill: 700, fillColor: rgb(0xA9B8FF), glow: -0.7)
        }
        return l
    }

    // MARK: - Every frame

    /// The background and light belong to the 3D view: set them again on a new one.
    func repaint() { painted = nil }

    func update(_ dt: Float, view: ARView?, village: Village, camera: SIMD3<Float>, target: SIMD3<Float>) {
        clock += dt
        if fade < 1 {
            fade = min(1, fade + dt / 3)
            shown = start.mixed(goal, smoothStep(fade))
        }
        func toward(_ value: inout Float, _ on: Bool) {
            let step = dt / 3
            value = on ? min(1, value + step) : max(0, value - step * 2)   // the old sky is gone before the new one is all there
        }
        toward(&sunsetAmount, mood == .sunset)
        toward(&starsAmount, mood == .stars)
        toward(&rainbowAmount, mood == .rainbow)
        toward(&rainAmount, mood == .rain)
        toward(&snowAmount, mood == .snow)
        let below = village.water.map { camera.y < $0 } ?? false
        under = ease(under, below ? 1 : 0, dt * 6)
        if !below && under < 0.01 { under = 0 }

        // Lights and the sky's color
        let sea = Self.rgb(0x3FA3C4) * (mood == .stars ? 0.45 : 1)
        let sky = shown.sky + (sea - shown.sky) * under
        let glow = shown.glow - 0.25 * under
        if painted == nil || painted!.sky != sky || painted!.glow != glow {
            view?.environment.background = .color(Self.color(sky))
            view?.environment.lighting.intensityExponent = glow
            painted = (sky, glow)
            sun.light.intensity = shown.sun * (1 - 0.25 * under)
            sun.light.color = Self.color(shown.sunColor + (Self.rgb(0xBFE9FF) - shown.sunColor) * under * 0.7)
            fill.light.intensity = shown.fill
            fill.light.color = Self.color(shown.fillColor)
            sun.look(at: .zero, from: shown.from, relativeTo: nil)
        }

        // Far away things
        far.position = [camera.x, 0, camera.z]
        show(sunset, sunsetAmount * (1 - under), in: far)
        show(stars, starsAmount * (1 - under), in: far)
        show(rainbow, rainbowAmount * 0.8 * (1 - under), in: far)
        if village.water != nil || haze.parent != nil {
            show(haze, under, in: near)
            haze.position = camera
        }

        updateDrops(dt, village: village, around: target, camera: camera)
        updateFlakes(dt, village: village, around: target, camera: camera)
        for p in village.puddles { p.update(rain: rainAmount, clock: clock) }

        // Snow slowly turns the ground white (the Snowy Hill always is).
        let white = scene == .snow ? 0 : snowAmount * 0.85
        if abs(white - shownGround) > 0.02 || (white != shownGround && (white == 0 || snowAmount == 1)) {
            shownGround = white
            for g in village.grounds {
                let c = Self.rgb(g.hex) + (Self.rgb(0xF3F7FC) - Self.rgb(g.hex)) * white
                g.entity.model?.materials = [SimpleMaterial(color: Self.color(c), roughness: .float(0.85), isMetallic: false)]
            }
        }
    }

    private func show(_ e: Entity, _ amount: Float, in parent: Entity) {
        if amount <= 0.002 {
            if e.parent != nil { e.removeFromParent() }
            return
        }
        if e.parent == nil { parent.addChild(e) }
        let old = e.components[OpacityComponent.self]?.opacity ?? -1
        if abs(old - amount) > 0.002 { e.components.set(OpacityComponent(opacity: amount)) }
    }

    /// Rain and snow never fall inside a house, a cave or the igloo, or under the sea.
    private func bottom(_ p: SIMD3<Float>, _ village: Village) -> Float? {
        let q = flat(p)
        if village.houseIndex(containing: q) != nil { return nil }
        return max(village.height(at: q), village.water ?? -100)
    }

    private func fallAgain(_ i: Int, _ n: Int, around: SIMD3<Float>, top: Float, reach: Float) -> SIMD3<Float> {
        let a = Float.random(in: 0..<(2 * .pi))
        let r = reach * sqrt(Float.random(in: 0.01...1))
        return SIMD3<Float>(around.x + r * sin(a), top + Float.random(in: 0...1.5), around.z + r * cos(a))
    }

    private func updateDrops(_ dt: Float, village: Village, around: SIMD3<Float>, camera: SIMD3<Float>) {
        guard rainAmount > 0 else {
            for d in drops where d.isEnabled { d.isEnabled = false }
            return
        }
        if drops.isEmpty {
            // Thin, pale and see-through: you notice the rain, it never covers anything.
            let mesh = MeshResource.generateBox(size: [0.014, 0.3, 0.014], cornerRadius: 0.006)
            var m = UnlitMaterial(color: UIColor(hex: 0xE4F2FF), applyPostProcessToneMap: false)
            m.blending = .transparent(opacity: .init(floatLiteral: 0.6))
            for i in 0..<130 {
                let d = ModelEntity(mesh: mesh, materials: [m])
                d.position = fallAgain(i, 130, around: around, top: 0, reach: 9)
                d.position.y = Float.random(in: 0...6)
                near.addChild(d)
                drops.append(d)
            }
        }
        let count = Int(Float(drops.count) * rainAmount)
        let hidden = under > 0.5
        for (i, d) in drops.enumerated() {
            var p = d.position
            p.y -= dt * 6.5
            let floor = bottom(p, village)
            if p.y < (floor ?? 100) || abs(p.x - around.x) > 10 || abs(p.z - around.z) > 10 {
                p = fallAgain(i, drops.count, around: around, top: max(around.y, 0) + 5.5, reach: 9)
            }
            d.position = p
            // Not right in front of the lens, where a drop would be a big streak.
            let on = i < count && !hidden && floor != nil && simd_distance(p, camera) > 1.8
            if d.isEnabled != on { d.isEnabled = on }
        }
    }

    private func updateFlakes(_ dt: Float, village: Village, around: SIMD3<Float>, camera: SIMD3<Float>) {
        guard snowAmount > 0 else {
            for f in flakes where f.isEnabled { f.isEnabled = false }
            return
        }
        if flakes.isEmpty {
            // Unlit, so they never turn grey in the shade; a touch of blue shows against the white.
            let mesh = MeshResource.generateSphere(radius: 0.048)
            // Without tone mapping off they are dimmed to grey.
            let white = UnlitMaterial(color: UIColor(hex: 0xF4F9FF), applyPostProcessToneMap: false)
            for i in 0..<90 {
                let f = ModelEntity(mesh: mesh, materials: [white])
                f.position = fallAgain(i, 90, around: around, top: 0, reach: 9)
                f.position.y = Float.random(in: 0...5.5)
                near.addChild(f)
                flakes.append(f)
            }
        }
        let count = Int(Float(flakes.count) * snowAmount)
        let hidden = under > 0.5
        for (i, f) in flakes.enumerated() {
            var p = f.position
            p.y -= dt * (0.5 + Float(i % 5) * 0.08)
            p.x += dt * 0.15 * sin(clock * 0.7 + Float(i))
            let floor = bottom(p, village)
            if p.y < (floor ?? 100) || abs(p.x - around.x) > 9.5 || abs(p.z - around.z) > 9.5 {
                p = fallAgain(i, flakes.count, around: around, top: max(around.y, 0) + 5, reach: 9)
            }
            f.position = p
            let on = i < count && !hidden && floor != nil && simd_distance(p, camera) > 1.2
            if f.isEnabled != on { f.isEnabled = on }
        }
    }

    // MARK: - Far away things (all built looking along +z, about 90 m out)

    /// A point in the sky: `side` and `up` in degrees from straight ahead on the horizon.
    private static func spot(_ side: Float, _ up: Float, _ r: Float) -> SIMD3<Float> {
        let a = side * .pi / 180, b = up * .pi / 180
        return [-r * cos(b) * sin(a), 2.5 + r * sin(b), r * cos(b) * cos(a)]
    }

    private static func plain(_ hex: UInt32) -> UnlitMaterial {
        UnlitMaterial(color: UIColor(hex: hex), applyPostProcessToneMap: false)
    }

    /// Pink and orange bands all round, and a big low sun.
    private func makeSunset() -> Entity {
        let g = Entity()
        let size = CGSize(width: 4, height: 512)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let picture = UIGraphicsImageRenderer(size: size, format: format).image { c in
            // Top of the sky to the bottom; the horizon is in the middle.
            let colors = [0x8FA4DA, 0xC3A6D6, 0xF7B3B5, 0xFFC58F, 0xFFD9A0, 0xFFD9A0].map { UIColor(hex: UInt32($0)).cgColor }
            let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray,
                                      locations: [0, 0.3, 0.4, 0.46, 0.5, 1])!
            c.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        }
        if let image = picture.cgImage,
           let texture = try? TextureResource(image: image, withName: nil, options: .init(semantic: .color)) {
            var m = UnlitMaterial(applyPostProcessToneMap: false)
            m.color = .init(tint: .white, texture: .init(texture))
            m.faceCulling = .front   // seen from the inside
            g.addChild(ModelEntity(mesh: .generateSphere(radius: 180), materials: [m]))
        }
        let ball = ModelEntity(mesh: .generateSphere(radius: 6), materials: [Self.plain(0xFFF0C2)])
        ball.position = Self.spot(-5, 5.5, 120)
        g.addChild(ball)
        return g
    }

    /// Stars that stay still, and a friendly moon.
    private func makeStars() -> Entity {
        let g = Entity()
        let mesh = MeshResource.generateSphere(radius: 0.32)
        let white = Self.plain(0xFFF8E0)
        for i in 0..<200 {
            // Spread evenly all round, and most of them low: that is where he looks.
            let k = Float(i)
            let up = (k * 0.7549).truncatingRemainder(dividingBy: 1)
            let star = ModelEntity(mesh: mesh, materials: [white])
            star.position = Self.spot((k * 137.508).truncatingRemainder(dividingBy: 360), i < 130 ? 1.5 + up * 13 : 14 + up * 54, 90)
            star.scale = SIMD3<Float>(repeating: 0.5 + 0.8 * (k * 0.5698).truncatingRemainder(dividingBy: 1))
            g.addChild(star)
        }
        moon.addChild(ModelEntity(mesh: .generateSphere(radius: 3), materials: [Self.plain(0xFFF4C8)]))
        moon.position = Self.spot(-3, 8, 88)
        g.addChild(moon)
        return g
    }

    /// The Earth as seen from the Moon: big and blue, with green land and soft white clouds.
    private func makeEarth() -> Entity {
        let size = CGSize(width: 512, height: 256)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let picture = UIGraphicsImageRenderer(size: size, format: format).image { c in
            UIColor(hex: 0x4E9BE6).setFill()
            c.fill(CGRect(origin: .zero, size: size))
            func blobs(_ hex: UInt32, _ alpha: CGFloat, _ list: [(CGFloat, CGFloat, CGFloat, CGFloat)]) {
                UIColor(hex: hex).withAlphaComponent(alpha).setFill()
                for (x, y, w, h) in list {
                    // Drawn again on both sides, so there is no seam at the back.
                    for shift: CGFloat in [-512, 0, 512] {
                        c.cgContext.fillEllipse(in: CGRect(x: x - w / 2 + shift, y: y - h / 2, width: w, height: h))
                    }
                }
            }
            blobs(0x7CC576, 1, [(60, 84, 74, 50), (92, 104, 46, 40), (110, 160, 44, 70), (124, 140, 46, 36), (196, 78, 90, 44),
                                (240, 96, 60, 44), (206, 138, 58, 74), (222, 120, 66, 40), (312, 84, 110, 54), (352, 108, 60, 44),
                                (402, 162, 60, 36), (446, 96, 44, 30), (20, 150, 40, 30)])
            blobs(0xFFFFFF, 1, [(128, 4, 300, 26), (384, 4, 300, 26), (128, 252, 300, 26), (384, 252, 300, 26)])
            blobs(0xFFFFFF, 0.8, [(50, 122, 80, 13), (84, 130, 60, 12), (170, 106, 76, 12), (262, 156, 92, 14), (292, 148, 56, 12),
                                  (372, 74, 84, 12), (430, 128, 78, 13), (150, 190, 90, 13), (340, 198, 96, 13), (224, 56, 80, 11)])
        }
        var m = Self.plain(0x4E9BE6)
        if let image = picture.cgImage,
           let texture = try? TextureResource(image: image, withName: nil, options: .init(semantic: .color)) {
            m = UnlitMaterial(applyPostProcessToneMap: false)
            m.color = .init(tint: .white, texture: .init(texture))
        }
        let ball = ModelEntity(mesh: .generateSphere(radius: 4.0), materials: [m])
        ball.position = Self.spot(5.3, 2.8, 86)
        ball.orientation = rotZ(0.3) * rotY(2.6)
        return ball
    }

    /// Six soft bands, small enough to see the whole arch on an iPhone held upright.
    private func makeRainbow() -> Entity {
        let g = Entity()
        let colors: [UInt32] = [0xFF7B7B, 0xFFB160, 0xFFE272, 0x8FE08A, 0x7CC4FF, 0xB79BFF]
        let r: Float = 90
        for (i, hex) in colors.enumerated() {
            let outer = 21 - Float(i) * 1.15
            let inner = outer - 1.15
            var points: [SIMD3<Float>] = []
            var faces: [UInt32] = []
            let n = 48
            for k in 0...n {
                let a = Float(k) / Float(n) * .pi
                points.append([outer * cos(a), 1 + outer * sin(a), r])
                points.append([inner * cos(a), 1 + inner * sin(a), r])
                if k < n {
                    let j = UInt32(k * 2)
                    faces += [j, j + 1, j + 2, j + 1, j + 3, j + 2]
                }
            }
            var d = MeshDescriptor(name: "band\(i)")
            d.positions = MeshBuffers.Positions(points)
            d.primitives = .triangles(faces)
            guard let mesh = try? MeshResource.generate(from: [d]) else { continue }
            var m = Self.plain(hex)
            m.faceCulling = .none
            g.addChild(ModelEntity(mesh: mesh, materials: [m]))
        }
        return g
    }

    /// Under the sea, things far away melt into the blue: a few see-through shells round the camera.
    private func makeHaze() -> Entity {
        let g = Entity()
        for r: Float in [7, 10, 13, 17, 22, 29, 38] {
            var m = Self.plain(0x3FA3C4)
            m.faceCulling = .front
            m.blending = .transparent(opacity: .init(floatLiteral: 0.17))
            g.addChild(ModelEntity(mesh: .generateSphere(radius: r), materials: [m]))
        }
        return g
    }
}

/// A shallow puddle that grows while it rains and dries up after. Stepping in it splashes.
@MainActor
final class Puddle {
    let center: SIMD2<Float>
    let radius: Float
    let entity = Entity()
    private let ring: ModelEntity
    private let phase: Float
    /// Someone is standing in it (so it splashes once, on the way in).
    var inside = Set<ObjectIdentifier>()
    private(set) var isWet = false

    init(at p: SIMD2<Float>, radius r: Float, phase: Float) {
        center = p
        radius = r
        self.phase = phase
        let water = ModelEntity(mesh: .generateCylinder(height: 0.012, radius: r),
                                materials: [SimpleMaterial(color: UIColor(hex: 0x86BFE0), roughness: .float(0.08), isMetallic: false)])
        entity.addChild(water)
        let second = ModelEntity(mesh: .generateCylinder(height: 0.012, radius: r * 0.62),
                                 materials: water.model?.materials ?? [])
        second.position = [r * 0.72, 0, r * 0.2]
        entity.addChild(second)
        var m = UnlitMaterial(color: UIColor(hex: 0xEAF6FF), applyPostProcessToneMap: false)
        m.blending = .transparent(opacity: .init(floatLiteral: 0.35))
        ring = ModelEntity(mesh: .generateCylinder(height: 0.004, radius: r * 0.5), materials: [m])
        entity.addChild(ring)
        entity.position = [p.x, 0.026, p.y]
        entity.orientation = rotY(phase * 3)
        entity.isEnabled = false
    }

    func update(rain: Float, clock: Float) {
        isWet = rain > 0.5
        let on = rain > 0.03
        if entity.isEnabled != on { entity.isEnabled = on }
        guard on else { return }
        entity.scale = [rain, 1, rain * 0.8]
        // One soft ring after another, as if a drop just fell in.
        let u = (clock * 0.7 + phase).truncatingRemainder(dividingBy: 1)
        ring.position = [0.2 * radius * sin(phase * 9 + floor(clock * 0.7 + phase) * 2), 0.008, 0]
        ring.scale = SIMD3<Float>(0.1 + u, 1, 0.1 + u) * (u > 0.85 ? (1 - u) / 0.15 + 0.01 : 1)
        ring.scale.y = 1
    }
}

extension Village {
    /// Finds open spots on the ground for the puddles. Always the same spots, so they come back
    /// where he remembers them.
    func placePuddles() {
        var seed: UInt32 = 41
        func rnd() -> Float {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Float(seed >> 8) / Float(1 << 24)
        }
        for _ in 0..<200 where puddles.count < 14 {
            let a = rnd() * 2 * .pi, d = 2.5 + rnd() * 12.5
            let p = SIMD2<Float>(d * sin(a), d * cos(a))
            let r = 0.5 + rnd() * 0.4
            let clear = isFree(p, level: 0, radius: r * 1.5)
                && (scene != .moon || height(at: p) < 0.001) && height(at: p) > -0.01 && height(at: p + SIMD2<Float>(0, -1.5)) > -0.01
                && !houses.contains { $0.contains(p, margin: 1.2) }
                && !pads.contains { simd_distance($0.center, p) < 2 }
                && !puddles.contains { simd_distance($0.center, p) < 2.6 }
                && !mounts.contains { simd_distance($0.position, p) < 2 }
                && !(scene == .pond && simd_distance(p, Self.pondCenter) < Self.pondRadius + 1.5)
                && !(scene == .snow && (simd_distance(p, Self.iceCenter) < Self.iceRadius + 1.2
                                        || simd_distance(p, Self.hillCenter) < Self.hillRadius))
            guard clear else { continue }
            let puddle = Puddle(at: p, radius: r, phase: rnd())
            root.addChild(puddle.entity)
            puddles.append(puddle)
        }
    }
}

/// The row of sky buttons. It stays open while he tries them all.
struct SkyPicker: View {
    let current: SkyMood
    let choose: (SkyMood) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(SkyMood.allCases) { mood in
                Button { choose(mood) } label: {
                    Text(mood.emoji)
                        .font(.system(size: 30))
                        .frame(maxWidth: 54)
                        .frame(height: 50)
                        .background(Circle().fill(mood == current ? Palette.selected.opacity(0.25) : Palette.tile))
                        .overlay(Circle().stroke(mood == current ? Palette.selected : Color.clear, lineWidth: 4))
                }
                .buttonStyle(SoftPressStyle())
                .accessibilityLabel(mood.name)
                .accessibilityAddTraits(mood == current ? .isSelected : [])
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 34, style: .continuous)
            .fill(Palette.panel.opacity(0.96))
            .shadow(color: .black.opacity(0.15), radius: 6, y: 2))
        .frame(maxWidth: 440)
    }
}
