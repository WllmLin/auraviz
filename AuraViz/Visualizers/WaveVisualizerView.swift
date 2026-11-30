import SwiftUI

/// One smoothed moment of the silk waves, kept for the afterglow trail: the
/// five ribbons' energies and the slow drum swells that shape them, so a past
/// crest can be redrawn at any stage size.
private struct SilkFrame {
    /// Smoothed energy of each ribbon's spectrum region, 0-1, back to front.
    var bands: [CGFloat] = [0, 0, 0, 0, 0]
    var volume: CGFloat = 0
    /// Slow drift phase in radians; the crests travel with it.
    var time: Double = 0
    /// Kick and bass, low-passed into a gentle tide that lifts the deep ribbons.
    var tide: CGFloat = 0
    /// Snares, low-passed into a soft warmth on the middle ribbons.
    var warmth: CGFloat = 0
    /// Hats, low-passed into the dust motes' sparkle.
    var sparkle: CGFloat = 0
}

/// Waves, the chill mode: five translucent silk ribbons drifting across the
/// stage like a slow tide seen at dusk — or aurora curtains, in a colder
/// theme. There is deliberately no graph paper, no centerpiece and no hard
/// neon edge: each ribbon is a long, low wave whose crest is the sum of a few
/// slow sines, filled with a gradient that dissolves into the dark below it
/// and lit only by a tinted sheen along its crest. The ribbons bleed off
/// both sides instead of pinching to a mirrored dome, so the water feels
/// endless.
///
/// The music moves the water, it does not shake it. Each ribbon owns one
/// broad, overlapping slice of the spectrum (sub at the back, air at the
/// front), followed with attack and release times of a third of a second to
/// a second, so notes swell a ribbon's swell and glow instead of spiking it.
/// Kicks and sustained bass become a slow tide lifting the deep front
/// ribbons, snares a faint warmth through the middle ones, and hats only
/// make the drifting dust motes glint. Every beat-driven brightness change
/// is small and low-passed, so nothing here can flash. At 0 beat reactivity
/// the drums drop out entirely and the ribbons just breathe with the volume;
/// in silence they keep flowing at a calm minimum, like water at rest.
struct WaveVisualizerView: View {
    var spectrum: [CGFloat]
    /// Retained for API compatibility; the ribbons are shaped from broad
    /// spectrum regions, not the raw waveform, to stay smooth.
    var waveform: [CGFloat]
    var volume: CGFloat
    var theme: ColorTheme
    var sensitivity: Double
    var isActive: Bool = true
    var beat = BeatAnalysis()
    /// 0 keeps the volume-only look; 1 applies the full (still gentle) beat effects.
    var beatReactivity: Double = 0
    /// Kicks swell the tide, snares warm the middle ribbons, hats sparkle the dust.
    var drumReactivity = DrumReactivity.off
    /// 0-1: how long the crest lines' afterglow lingers.
    var afterglow: Double = 0

    @State private var system = SilkSystem()
    /// Recent crests, for the soft trail they leave as they travel. Sparse:
    /// each echo is five full curves.
    @State private var trail = AfterglowTrail<SilkFrame>(sampleInterval: 1.0 / 12)

    private struct Ribbon {
        /// Crest height as a fraction of the stage height.
        var baseY: CGFloat
        /// How far the silk hangs below its crest, as a fraction of the height.
        var thickness: CGFloat
        /// Whole wavelengths across the stage; deliberately few and long.
        var cycles: Double
        /// Drift speed relative to the shared phase.
        var speed: Double
        /// Travel direction; neighboring ribbons counter-flow for depth.
        var direction: Double
        /// Where this ribbon sits in the theme's gradient, back to front.
        var colorU: Double
        /// Peak fill opacity before the ribbon's energy scales it.
        var alpha: Double
    }

    /// Back to front: higher, thinner, slower and paler at the back; lower,
    /// thicker and richer at the front, like swells rolling toward shore.
    private static let ribbons = [
        Ribbon(baseY: 0.27, thickness: 0.13, cycles: 1.05, speed: 0.45, direction: 1.0, colorU: 0.00, alpha: 0.30),
        Ribbon(baseY: 0.39, thickness: 0.16, cycles: 1.35, speed: 0.62, direction: -0.8, colorU: 0.25, alpha: 0.38),
        Ribbon(baseY: 0.51, thickness: 0.19, cycles: 1.65, speed: 0.82, direction: 1.0, colorU: 0.50, alpha: 0.46),
        Ribbon(baseY: 0.63, thickness: 0.22, cycles: 1.95, speed: 1.02, direction: -1.0, colorU: 0.75, alpha: 0.54),
        Ribbon(baseY: 0.75, thickness: 0.25, cycles: 2.25, speed: 1.28, direction: 1.0, colorU: 1.00, alpha: 0.62),
    ]

    /// Dust motes floating in the light above the water.
    private static let moteCount = 26

    var body: some View {
        let palette = ThemePalette(theme: theme)
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isActive)) { timeline in
            let now = BeatClock.time(for: timeline.date)
            let drums = drumReactivity.scaled(by: beatReactivity)
            let frame = system.advance(
                to: timeline.date.timeIntervalSinceReferenceDate,
                now: now,
                beat: beat,
                spectrum: spectrum,
                volume: Double(volume),
                sensitivity: sensitivity,
                beatReactivity: beatReactivity,
                drums: drums,
                isActive: isActive
            )
            let echoes = trail.update(frame, at: now, amount: afterglow, isActive: isActive)
            Canvas { context, size in
                draw(in: context, size: size, frame: frame, echoes: echoes, palette: palette)
            }
        }
        .background(Color.clear)
    }

    // MARK: - Drawing

    private func draw(in context: GraphicsContext, size: CGSize, frame: SilkFrame, echoes: [AfterglowEcho<SilkFrame>], palette: ThemePalette) {
        let w = size.width
        let h = size.height
        guard w > 0, h > 0 else { return }
        let s = size.visualizerScale
        // Keep the curve's segments short on wide outputs.
        let points = max(120, Int(w / 6))

        drawHaze(in: context, size: size, frame: frame, palette: palette)

        // The crests' afterglow: where the silk just was, under the live
        // ribbons so it reads as light left in the water.
        for echo in echoes {
            var glow = context
            glow.blendMode = .plusLighter
            glow.opacity = 0.55 * echo.fade
            for (idx, ribbon) in Self.ribbons.enumerated() {
                let path = crestPath(frame: echo.frame, ribbon: ribbon, index: idx, size: size, points: max(80, Int(w / 9)), lag: 0, drop: 0)
                let color = palette.sample(ribbon.colorU).color
                glow.stroke(path, with: .color(color.opacity(0.10)), lineWidth: 7 * s)
                glow.stroke(path, with: .color(color.opacity(0.35)), lineWidth: 1.4 * s)
            }
        }

        for (idx, ribbon) in Self.ribbons.enumerated() {
            drawRibbon(in: context, size: size, frame: frame, ribbon: ribbon, index: idx, points: points, scale: s, palette: palette)
        }

        drawMotes(in: context, size: size, frame: frame, scale: s, palette: palette)
    }

    /// Two soft washes of theme light behind the water — a broad glow high
    /// on the stage, like the last light in a sky, and a deeper one low
    /// behind the front swell — plus a faint deepening toward the bottom so
    /// the front ribbon settles into the dark instead of floating on it.
    private func drawHaze(in context: GraphicsContext, size: CGSize, frame: SilkFrame, palette: ThemePalette) {
        let w = size.width
        let h = size.height
        let side = min(w, h)
        var glow = context
        glow.blendMode = .plusLighter

        let skyCenter = CGPoint(x: w * CGFloat(0.5 + 0.05 * sin(frame.time * 0.13)), y: h * 0.38)
        let skyRadius = side * CGFloat(0.62 + 0.08 * Double(frame.volume))
        let skyColor = palette.sample(0.35).color
        let skyAlpha = 0.09 + 0.10 * Double(frame.volume) + 0.05 * Double(frame.warmth)
        glow.fill(
            Path(ellipseIn: CGRect(x: skyCenter.x - skyRadius, y: skyCenter.y - skyRadius, width: skyRadius * 2, height: skyRadius * 2)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: skyColor.opacity(skyAlpha), location: 0),
                    .init(color: skyColor.opacity(skyAlpha * 0.45), location: 0.45),
                    .init(color: .clear, location: 1),
                ]),
                center: skyCenter, startRadius: 0, endRadius: skyRadius
            )
        )

        let deepCenter = CGPoint(x: w * 0.70, y: h * 0.80)
        let deepRadius = side * CGFloat(0.44 + 0.10 * Double(frame.tide))
        let deepColor = palette.sample(0.9).color
        let deepAlpha = 0.06 + 0.09 * Double(frame.tide)
        glow.fill(
            Path(ellipseIn: CGRect(x: deepCenter.x - deepRadius, y: deepCenter.y - deepRadius, width: deepRadius * 2, height: deepRadius * 2)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: deepColor.opacity(deepAlpha), location: 0),
                    .init(color: deepColor.opacity(deepAlpha * 0.4), location: 0.5),
                    .init(color: .clear, location: 1),
                ]),
                center: deepCenter, startRadius: 0, endRadius: deepRadius
            )
        )

        let bottomColor = palette.sample(1).color
        context.fill(
            Path(CGRect(x: 0, y: h * 0.55, width: w, height: h * 0.45)),
            with: .linearGradient(
                Gradient(colors: [.clear, bottomColor.opacity(0.10 + 0.05 * Double(frame.volume))]),
                startPoint: CGPoint(x: 0, y: h * 0.55),
                endPoint: CGPoint(x: 0, y: h)
            )
        )
    }

    /// One ribbon: silk hanging from its crest, filled so it dissolves
    /// downward, with a wide faint glow and a thin tinted sheen on the crest
    /// itself. The sheen is the theme color lifted a little toward white,
    /// never a white line, so the edge stays soft at any brightness.
    private func drawRibbon(in context: GraphicsContext, size: CGSize, frame: SilkFrame, ribbon: Ribbon, index idx: Int, points: Int, scale s: CGFloat, palette: ThemePalette) {
        let h = size.height
        let energy = Self.energy(of: frame, index: idx)
        let rgb = palette.sample(ribbon.colorU)
        let color = rgb.color
        // Snare warmth lives mostly in the middle ribbons.
        let warmth = Double(frame.warmth) * (idx >= 1 && idx <= 3 ? 1.0 : 0.35)

        let crest = crestPath(frame: frame, ribbon: ribbon, index: idx, size: size, points: points, lag: 0, drop: 0)
        // The silk's lower edge follows the crest a little behind in phase,
        // so the band twists gently instead of hanging as a stiff slab.
        let fill = bandPath(frame: frame, ribbon: ribbon, index: idx, size: size, points: points)

        let fillAlpha = min(0.72, ribbon.alpha * (0.55 + 0.55 * Double(energy)) + 0.08 * warmth)
        let topY = ribbon.baseY * h - ribbon.thickness * h * 0.35
        let bottomY = ribbon.baseY * h + ribbon.thickness * h * 1.15
        context.fill(fill, with: .linearGradient(
            Gradient(stops: [
                .init(color: color.opacity(fillAlpha), location: 0),
                .init(color: color.opacity(fillAlpha * 0.42), location: 0.45),
                .init(color: .clear, location: 1),
            ]),
            startPoint: CGPoint(x: 0, y: topY),
            endPoint: CGPoint(x: 0, y: bottomY)
        ))

        var glow = context
        glow.blendMode = .plusLighter
        glow.stroke(crest, with: .color(color.opacity(0.06 + 0.08 * Double(energy))), lineWidth: 7 * s)
        let sheen = rgb.towardWhite(0.28 + 0.14 * warmth).color
        glow.stroke(crest, with: .color(sheen.opacity(0.14 + 0.20 * Double(energy) + 0.06 * warmth)), lineWidth: (1.1 + 0.5 * energy) * s)
    }

    /// Dust in the light: slow motes wandering sideways and bobbing, their
    /// twinkle on a period of seconds. Hats only raise their glint a little;
    /// they never strobe with the sizzle.
    private func drawMotes(in context: GraphicsContext, size: CGSize, frame: SilkFrame, scale s: CGFloat, palette: ThemePalette) {
        let w = size.width
        let h = size.height
        var glow = context
        glow.blendMode = .plusLighter
        for i in 0..<Self.moteCount {
            let seedX = Self.hash01(i, 1)
            let seedY = Self.hash01(i, 2)
            let drift = frame.time * (0.030 + 0.030 * Self.hash01(i, 3))
            let x = CGFloat(Self.fract(seedX + drift)) * w
            let bob = CGFloat(sin(frame.time * (0.5 + Self.hash01(i, 5)) + seedY * 6.283)) * 6 * s
            let y = CGFloat(0.08 + 0.84 * seedY) * h + bob
            let radius = CGFloat(0.7 + 1.6 * Self.hash01(i, 4)) * s
            let twinkle = 0.5 + 0.5 * sin(frame.time * (0.45 + 0.55 * Self.hash01(i, 6)) + seedX * 6.283)
            let glint = Double(frame.sparkle) * (i % 3 == 0 ? 0.12 : 0.04) * twinkle
            let alpha = min(0.30, (0.04 + 0.10 * twinkle) * (0.6 + 0.6 * Double(frame.volume)) + glint)
            let color = palette.sample(Self.hash01(i, 7)).towardWhite(0.45).color
            glow.fill(
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                with: .color(color.opacity(alpha))
            )
        }
    }

    // MARK: - Curve construction

    /// A ribbon edge at phase lag `lag`, dropped `drop` below the crest. The
    /// wave runs from a little off one side of the stage to a little off the
    /// other, with no edge fade, so it reads as a slice of endless water.
    private func crestPath(frame: SilkFrame, ribbon: Ribbon, index idx: Int, size: CGSize, points: Int, lag: Double, drop: CGFloat) -> Path {
        var path = Path()
        let w = size.width
        guard w > 0, points > 0 else { return path }
        for i in 0...points {
            let u = -0.04 + 1.08 * Double(i) / Double(points)
            let point = CGPoint(x: CGFloat(u) * w, y: crestY(u: u, frame: frame, ribbon: ribbon, index: idx, height: size.height, lag: lag) + drop)
            if i == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }

    /// The closed silk band: along the crest, then back along its hem — the
    /// same wave lagging 0.7 radians behind and dropped by the thickness.
    private func bandPath(frame: SilkFrame, ribbon: Ribbon, index idx: Int, size: CGSize, points: Int) -> Path {
        var path = Path()
        let w = size.width
        let h = size.height
        guard w > 0, h > 0, points > 0 else { return path }
        for i in 0...points {
            let u = -0.04 + 1.08 * Double(i) / Double(points)
            let point = CGPoint(x: CGFloat(u) * w, y: crestY(u: u, frame: frame, ribbon: ribbon, index: idx, height: h, lag: 0))
            if i == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        for i in stride(from: points, through: 0, by: -1) {
            let u = -0.04 + 1.08 * Double(i) / Double(points)
            let point = CGPoint(x: CGFloat(u) * w, y: crestY(u: u, frame: frame, ribbon: ribbon, index: idx, height: h, lag: 0.7) + ribbon.thickness * h)
            path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }

    /// The crest height at stage fraction `u`: three slow sines, the longest
    /// carrying the swell, the others only rippling it. Their weights sum to
    /// 1.56, which normalizes the peak. The tide lifts the deeper (front)
    /// ribbons a little more than the back ones.
    private func crestY(u: Double, frame: SilkFrame, ribbon: Ribbon, index idx: Int, height h: CGFloat, lag: Double) -> CGFloat {
        let energy = Double(Self.energy(of: frame, index: idx))
        let phase = frame.time * ribbon.speed * ribbon.direction - lag + Double(idx) * 1.7
        let wave = sin(2 * .pi * ribbon.cycles * u - phase)
            + 0.38 * sin(2 * .pi * ribbon.cycles * 2.3 * u + phase * 1.35 + 0.9)
            + 0.18 * sin(2 * .pi * 0.65 * u + phase * 0.5)
        let amplitude = h * CGFloat(0.012 + 0.003 * Double(idx) + energy * (0.016 + 0.005 * Double(idx)))
        let tideLift = CGFloat(frame.tide) * h * CGFloat(0.004 + 0.003 * Double(idx))
        return ribbon.baseY * h - tideLift + CGFloat(wave / 1.56) * amplitude
    }

    /// How alive one ribbon is: mostly its own spectrum slice, lifted a
    /// little by the overall volume so quiet passages still move together.
    private static func energy(of frame: SilkFrame, index idx: Int) -> CGFloat {
        guard idx >= 0, idx < frame.bands.count else { return frame.volume }
        return min(1, max(0, frame.bands[idx] * 0.85 + frame.volume * 0.30))
    }

    /// Deterministic 0..<1 hash (SplitMix64, as in the glitch transition),
    /// so the preview and the output scatter the same motes.
    private static func hash01(_ index: Int, _ salt: Int) -> Double {
        var z = UInt64(bitPattern: Int64(index &* 97 &+ salt &* 7_919)) &* 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / Double(1 << 53)
    }

    private static func fract(_ x: Double) -> Double {
        x - floor(x)
    }
}

/// The ribbons' slow followers. A class so it can advance inside a
/// `TimelineView` update without invalidating SwiftUI state. Everything the
/// audio drives passes through an exponential follower with a time constant
/// of at least 0.15 s and up to just over a second — far slower than the
/// other modes' followers — which is what makes loud passages
/// swell instead of jumping, and keeps any drum brightness far from a flash.
private final class SilkSystem {
    /// Broad overlapping spectrum slices, back ribbon to front: sub, low,
    /// low-mid, high-mid, air. The overlap keeps neighboring ribbons moving
    /// as one body of water.
    private static let bandRanges: [Range<Int>] = [0..<8, 6..<16, 14..<28, 26..<44, 42..<64]
    private static let bandAttack: TimeInterval = 0.35
    private static let bandRelease: TimeInterval = 0.9
    private static let volumeAttack: TimeInterval = 0.4
    private static let volumeRelease: TimeInterval = 1.2
    private static let tideAttack: TimeInterval = 0.25
    private static let tideRelease: TimeInterval = 1.1
    private static let warmthAttack: TimeInterval = 0.2
    private static let warmthRelease: TimeInterval = 0.8
    private static let sparkleAttack: TimeInterval = 0.15
    private static let sparkleRelease: TimeInterval = 0.55
    /// Drift in radians per second, or per beat once tempo-synced. A crest
    /// takes roughly twenty seconds to travel the stage either way.
    private static let wallRate = 0.32
    private static let gridRate = 0.16

    private let drift = BeatSyncedPhase()
    private var bands = [Double](repeating: 0, count: 5)
    private var volumeLevel = 0.0
    private var tide = 0.0
    private var warmth = 0.0
    private var sparkle = 0.0
    private var lastTime: TimeInterval?
    private var snapshot = SilkFrame()

    func advance(to time: TimeInterval, now: TimeInterval, beat: BeatAnalysis, spectrum: [CGFloat], volume: Double, sensitivity: Double, beatReactivity: Double, drums: DrumReactivity, isActive: Bool) -> SilkFrame {
        // Clamped so resuming after a pause continues instead of jumping.
        let dt = lastTime.map { min(0.1, max(0, time - $0)) } ?? 1.0 / 60
        lastTime = time
        guard isActive, dt > 0 else { return snapshot }

        // Plain beat phase, no surge: the drift may lean on the tempo, but
        // it never lunges after a beat.
        let synced = beat.bpm > 0 ? beatReactivity : 0
        let phase = drift.advance(
            to: time,
            wallRate: Self.wallRate,
            gridPhase: beat.clock.beatPhase(at: now),
            gridRate: Self.gridRate,
            nominalGridSpeed: beat.clock.beatsPerSecond,
            reactivity: synced
        )

        // Sensitivity is mostly baked into the published spectrum already;
        // this gentle factor is only a trim, as in the Kaleidoscope.
        let gain = 0.75 + 0.25 * min(2.2, max(0.3, sensitivity))
        for k in bands.indices {
            let range = Self.bandRanges[k]
            var target = 0.0
            let upper = min(range.upperBound, spectrum.count)
            if upper > range.lowerBound {
                var sum: CGFloat = 0
                for b in range.lowerBound..<upper { sum += spectrum[b] }
                target = min(1, max(0, Double(sum) / Double(upper - range.lowerBound) * gain))
            }
            bands[k] = Self.follow(bands[k], toward: target, dt: dt, attack: Self.bandAttack, release: Self.bandRelease)
        }

        volumeLevel = Self.follow(volumeLevel, toward: min(1, max(0, volume)), dt: dt, attack: Self.volumeAttack, release: Self.volumeRelease)

        // Drums arrive already scaled by the master beat reactivity, so at
        // 0 every target here is 0 and only the volume moves the water.
        let bass = beatReactivity * Double(min(1, max(0, beat.bassEnvelope(at: now))))
        let tideTarget = min(1, 0.65 * bass + drums.kick * beat.kick.pulse(at: now))
        tide = Self.follow(tide, toward: tideTarget, dt: dt, attack: Self.tideAttack, release: Self.tideRelease)
        let warmthTarget = min(1, drums.snare * beat.snare.pulse(at: now))
        warmth = Self.follow(warmth, toward: warmthTarget, dt: dt, attack: Self.warmthAttack, release: Self.warmthRelease)
        let sparkleTarget = min(1, drums.hat * Double(beat.hat.envelope(at: now)))
        sparkle = Self.follow(sparkle, toward: sparkleTarget, dt: dt, attack: Self.sparkleAttack, release: Self.sparkleRelease)

        snapshot = SilkFrame(
            bands: bands.map { CGFloat($0) },
            volume: CGFloat(volumeLevel),
            time: phase,
            tide: CGFloat(tide),
            warmth: CGFloat(warmth),
            sparkle: CGFloat(sparkle)
        )
        return snapshot
    }

    private static func follow(_ value: Double, toward target: Double, dt: TimeInterval, attack: TimeInterval, release: TimeInterval) -> Double {
        let tau = target > value ? attack : release
        return value + (target - value) * (1 - exp(-dt / tau))
    }
}


