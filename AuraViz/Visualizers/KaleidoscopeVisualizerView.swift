import AppKit
import SwiftUI

/// Liquid kaleidoscope: eight mirrored petals around a soft center flower,
/// drawn as glowing stained glass on black. Five petal rings drift outward
/// — one slow zoom cycle per two bars once a tempo is known, a lazy
/// volume-driven cruise until then — while the whole mandala turns slowly,
/// one turn per 48 beats, breathing gently even in silence. Fine rays run
/// along every petal edge and center (sixteen in all), a soft note bloom
/// rides each petal, and the colors melt through the theme's gradient as
/// the rings expand, violet to magenta to cyan in the Aurora theme.
///
/// Everything musical is low-passed before it reaches the drawing, so the
/// mandala swells and settles instead of snapping: smoothed energy sets
/// the cruise speeds, each petal blooms into its neighbours, the loudest
/// petal glows up and down over a beat rather than switching, and drum
/// hits ease in and sigh out. Each petal still owns one octave-spaced
/// slice of the 64-band spectrum (bass petals answer low notes, treble
/// petals high ones); kicks swell the mandala and warm the flower, held
/// to the 3-per-second strobe limit; snares swing the mirror a little
/// and lift the outlines toward white; hats dust the petal tips.
struct KaleidoscopeVisualizerView: View {
    var spectrum: [CGFloat]
    var volume: CGFloat
    var theme: ColorTheme
    var sensitivity: Double
    var isActive: Bool = true
    var beat = BeatAnalysis()
    /// 0 keeps the volume-only look; 1 applies the full beat effects.
    var beatReactivity: Double = 0
    /// Kicks pump the mandala, snares flip the mirror, hats glint the tips.
    var drumReactivity = DrumReactivity.off
    /// 0-1: how long the flying wedges' afterglow trails.
    var afterglow: Double = 0

    @State private var system = KaleidoscopeSystem()
    /// Eases the raw drum pulses before they move or brighten anything.
    @State private var accentSmoother = KaleidoscopeAccentSmoother()
    /// Recent frames, for the afterglow the petals leave as they drift out.
    /// At the shared 30 Hz cadence: sparser echoes strobe against the
    /// 60 fps live frame and read as jerk.
    @State private var trail = AfterglowTrail<KaleidoscopeEcho>(sampleInterval: 1.0 / 30)

    /// Echoes glow at most this bright; the plus-lighter stacking adds up.
    private static let afterglowStrength = 0.38

    /// Mirrored petals around the center; sixteen rays with the centers.
    private static let sectors = 8
    /// Petal rings in flight at once. Five thin rings read as a continuous
    /// drift; three fat ones left gaps that stepped from ring to ring.
    private static let ringCount = 5

    var body: some View {
        let palette = ThemePalette(theme: theme)
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !isActive)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let now = BeatClock.time(for: timeline.date)
            let frame = system.advance(
                to: t,
                now: now,
                beat: beat,
                spectrum: spectrum,
                volume: Double(volume),
                sensitivity: sensitivity,
                beatReactivity: beatReactivity,
                isActive: isActive
            )
            let drums = drumReactivity.scaled(by: beatReactivity)
            // Raw pulses step to full on the hit frame; ease them before
            // anything rotates, swells or brightens, or every hit snaps.
            let smoothed = accentSmoother.advance(
                to: now,
                kick: isActive ? drums.kick * beat.kick.pulse(at: now) : 0,
                snare: isActive ? drums.snare * beat.snare.pulse(at: now) : 0,
                hat: isActive ? drums.hat * beat.hat.pulse(at: now) : 0,
                isActive: isActive
            )
            let accents = KaleidoscopeDrumAccents(kick: smoothed.kick, snare: smoothed.snare, hat: smoothed.hat, hatHits: beat.hat)
            let echoes = trail.update(KaleidoscopeEcho(frame: frame, kick: accents.kick, snare: accents.snare), at: now, amount: afterglow, isActive: isActive)
            Canvas { context, size in
                draw(in: context, size: size, frame: frame, accents: accents, echoes: echoes, palette: palette)
            }
        }
        .background(Color.clear)
    }

    // MARK: - Drawing

    private func draw(in context: GraphicsContext, size: CGSize, frame: KaleidoscopeFrame, accents: KaleidoscopeDrumAccents, echoes: [AfterglowEcho<KaleidoscopeEcho>], palette: ThemePalette) {
        let w = size.width
        let h = size.height
        guard w > 0, h > 0 else { return }
        let s = size.visualizerScale
        let center = CGPoint(x: w / 2, y: h / 2)
        // The mandala is round: it fills the short side and bleeds off the
        // long one, like the clip, instead of stretching into an ellipse.
        let reach = hypot(w, h) / 2
        let sector = 2 * Double.pi / Double(Self.sectors)
        // Snares lean the mirror a little over and back (was half a wedge:
        // a 22° snap every snare). The accent is already eased, and the
        // slow breath keeps the mandala alive between hits.
        let sway = 0.012 * sin(frame.breathTime * 2 * .pi / 11.0)
        let rotation = frame.rotation + accents.snare * sector * 0.16 + sway
        let breath = 1 + 0.018 * sin(frame.breathTime * 2 * .pi / 7.0) + 0.010 * sin(frame.breathTime * 2 * .pi / 13.0 + 1.7)
        let pump = breath * (1 + 0.028 * accents.kick + 0.018 * frame.flash)
        let level = min(1.0, 0.34 + 0.34 * frame.energy + 0.22 * frame.bass + 0.22 * frame.flash)
        var glow = context
        glow.blendMode = .plusLighter

        drawHaze(in: glow, center: center, reach: reach, frame: frame, palette: palette)
        drawRays(in: glow, center: center, reach: reach, scale: s, rotation: rotation, sector: sector, frame: frame, level: level, palette: palette)
        for echo in echoes {
            var faded = glow
            faded.opacity = Self.afterglowStrength * echo.fade
            drawRingEchoes(of: echo.frame, in: faded, center: center, reach: reach, scale: s, sector: sector, palette: palette)
        }
        for ring in 0..<Self.ringCount {
            drawRing(ring, in: glow, center: center, reach: reach, scale: s, rotation: rotation, sector: sector, pump: pump, frame: frame, accents: accents, palette: palette)
        }
        drawCenter(in: glow, center: center, reach: reach, scale: s, rotation: rotation, frame: frame, accents: accents, palette: palette)
    }

    /// Two soft color washes behind the petals, swelling slowly with the
    /// smoothed bass. The second hue sits half a palette turn away so the
    /// depth shifts as the colors melt, instead of one flat halo pumping.
    private func drawHaze(in glow: GraphicsContext, center: CGPoint, reach: CGFloat, frame: KaleidoscopeFrame, palette: ThemePalette) {
        let layers: [(offset: Double, scale: Double, strength: Double)] = [(0, 0.62, 1.0), (0.5, 0.40, 0.55)]
        for layer in layers {
            let radius = reach * CGFloat(layer.scale + 0.12 * frame.bass)
            let color = palette.sample((frame.colorCycle + layer.offset).truncatingRemainder(dividingBy: 1)).color
            let core = (0.10 + 0.10 * frame.bass + 0.06 * frame.flash) * layer.strength
            glow.fill(
                Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: color.opacity(core), location: 0),
                        .init(color: color.opacity(core * 0.45), location: 0.45),
                        .init(color: color.opacity(core * 0.12), location: 0.75),
                        .init(color: .clear, location: 1),
                    ]),
                    center: center, startRadius: 0, endRadius: radius
                )
            )
        }
    }

    /// Sixteen fine rays: one along each petal boundary and one along each
    /// petal center, warm at the core and dissolving into the haze. Their
    /// brightness follows the smoothed note energy of the petals they
    /// separate, so they breathe instead of flickering with the spectrum.
    private func drawRays(in glow: GraphicsContext, center: CGPoint, reach: CGFloat, scale s: CGFloat, rotation: Double, sector: Double, frame: KaleidoscopeFrame, level: Double, palette: ThemePalette) {
        let inner = reach * 0.02
        for k in 0..<Self.sectors {
            let boundary = rotation + Double(k) * sector - sector / 2
            let mid = rotation + Double(k) * sector
            let energy = frame.wedgeEnergies[k]
            let color = palette.sample((Double(k) / Double(Self.sectors) + frame.colorCycle).truncatingRemainder(dividingBy: 1)).color
            let core = palette.sample(Double(k) / Double(Self.sectors)).towardWhite(0.35).color
            for (angle, brightness) in [(boundary, 0.50 + 0.35 * energy), (mid, 0.38 + 0.42 * energy)] {
                let end = CGPoint(x: center.x + CGFloat(cos(angle)) * reach * 1.05, y: center.y + CGFloat(sin(angle)) * reach * 1.05)
                let start = CGPoint(x: center.x + CGFloat(cos(angle)) * inner, y: center.y + CGFloat(sin(angle)) * inner)
                var ray = Path()
                ray.move(to: start)
                ray.addLine(to: end)
                func shading(_ c: Color, _ a: Double) -> GraphicsContext.Shading {
                    .linearGradient(Gradient(stops: [
                        .init(color: c.opacity(min(1, a)), location: 0),
                        .init(color: c.opacity(min(1, a) * 0.35), location: 0.45),
                        .init(color: c.opacity(0), location: 1),
                    ]), startPoint: start, endPoint: end)
                }
                let alpha = min(1, level * brightness)
                glow.stroke(ray, with: shading(color, alpha * 0.07), lineWidth: 16 * s)
                glow.stroke(ray, with: shading(color, alpha * 0.20), lineWidth: 4.5 * s)
                glow.stroke(ray, with: shading(core, alpha * 0.50), lineWidth: 0.9 * s)
            }
        }
    }

    /// One drifting ring of eight mirrored petals. Progress runs 0 at the
    /// center to 1 past the corners; the radius eases in and out (mostly
    /// smoothstep, a little linear cruise) so rings are born and dissolve
    /// without a velocity kink, and the fade holds a soft plateau between.
    private func drawRing(_ ring: Int, in glow: GraphicsContext, center: CGPoint, reach: CGFloat, scale s: CGFloat, rotation: Double, sector: Double, pump: Double, frame: KaleidoscopeFrame, accents: KaleidoscopeDrumAccents, palette: ThemePalette) {
        let progress = (frame.zoom + Double(ring) / Double(Self.ringCount)).truncatingRemainder(dividingBy: 1)
        let flight = Self.flightRadius(progress)
        let outer = reach * CGFloat(1.15 * flight * pump)
        guard outer > 6 * s else { return }
        let inner = outer * 0.58
        let fade = Self.ringFade(progress)
        guard fade > 0.02 else { return }
        // Fixed petal widths; the note bloom inside carries the energy, so
        // the silhouette itself never twitches with the spectrum.
        let halfInner = sector * 0.44
        let halfOuter = sector * 0.30

        for k in 0..<Self.sectors {
            let mid = rotation + Double(k) * sector
            let energy = frame.wedgeEnergies[k]
            let peakGlow = k < frame.peakGlows.count ? frame.peakGlows[k] : 0
            let base = palette.sample((progress * 0.45 + Double(k) * 0.03 + frame.colorCycle).truncatingRemainder(dividingBy: 1))
            let rgb = accents.snare > 0.01 ? base.towardWhite(0.22 * accents.snare) : base
            let color = rgb.color
            let hot = rgb.towardWhite(0.25 + 0.35 * peakGlow).color
            let alpha = min(1, fade * (0.38 + 0.30 * frame.energy + 0.38 * energy + 0.20 * frame.flash))

            // Curved petal, mirrored per sector: neighbours lean their
            // blooms opposite ways across the boundary. A whisper of fill
            // turns wireframe into stained glass; round joins keep the
            // corners from sparkling as the ring scales.
            let petal = wedgePath(center: center, mid: mid, inner: inner, outer: outer, halfInner: halfInner, halfOuter: halfOuter)
            glow.fill(petal, with: .color(color.opacity(alpha * (0.05 + 0.07 * energy))))
            glow.stroke(petal, with: .color(color.opacity(alpha * 0.10)), style: StrokeStyle(lineWidth: 10 * s * CGFloat(0.35 + flight), lineCap: .round, lineJoin: .round))
            glow.stroke(petal, with: .color(color.opacity(alpha * 0.62)), style: StrokeStyle(lineWidth: (0.9 + 0.9 * flight) * s, lineCap: .round, lineJoin: .round))
            glow.stroke(petal, with: .color(hot.opacity(alpha * (0.22 + 0.45 * peakGlow))), style: StrokeStyle(lineWidth: 0.6 * s, lineCap: .round, lineJoin: .round))

            // The note bloom: a soft radial capsule whose reach and width
            // follow its petal's smoothed band, slanted across the center
            // so mirrored neighbours form gentle chevrons.
            let slant = (k % 2 == 0 ? 1.0 : -1.0) * sector * 0.05
            let barStart = point(center: center, angle: mid - slant, radius: inner * 0.94)
            let barEndRadius = inner + (outer - inner) * CGFloat(0.60 + 0.30 * energy)
            let barEnd = point(center: center, angle: mid + slant, radius: barEndRadius)
            var bar = Path()
            bar.move(to: barStart)
            bar.addLine(to: barEnd)
            let barWidth = (3.2 + 5.5 * energy + 4.5 * flight) * s
            glow.stroke(bar, with: .linearGradient(Gradient(colors: [color.opacity(alpha * 0.16), color.opacity(alpha * 0.03)]), startPoint: barStart, endPoint: barEnd), style: StrokeStyle(lineWidth: barWidth * 2.8, lineCap: .round))
            glow.stroke(bar, with: .linearGradient(Gradient(colors: [hot.opacity(alpha * 0.85), color.opacity(alpha * 0.55)]), startPoint: barStart, endPoint: barEnd), style: StrokeStyle(lineWidth: barWidth, lineCap: .round))
            glow.stroke(bar, with: .color(.white.opacity(alpha * (0.16 + 0.32 * peakGlow))), style: StrokeStyle(lineWidth: max(0.7 * s, barWidth * 0.18), lineCap: .round))

            // Hat dust: the per-hit scatter sets each tip's share, scaled
            // continuously by the eased hat, so tips bloom and fade
            // instead of popping on and off at a threshold.
            let dust = accents.hat * max(0, 0.55 - accents.hatHits.scatter(ring * Self.sectors + k)) / 0.55
            if dust > 0.03 {
                let tip = point(center: center, angle: mid, radius: outer * 1.04)
                let r = (1.1 + 2.0 * dust) * s
                glow.fill(Path(ellipseIn: CGRect(x: tip.x - r * 2.4, y: tip.y - r * 2.4, width: r * 4.8, height: r * 4.8)), with: .radialGradient(Gradient(colors: [.white.opacity(min(1, dust * alpha * 0.45)), .clear]), center: tip, startRadius: 0, endRadius: r * 2.4))
                glow.fill(Path(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(min(1, dust * alpha * 0.85))))
            }
        }
    }

    /// Ring radius for progress 0-1: smoothstep for velvet ends, a little
    /// linear cruise so the middle neither rushes nor stalls.
    private static func flightRadius(_ p: Double) -> Double {
        0.25 * p + 0.75 * (p * p * (3 - 2 * p))
    }

    /// Ring opacity for progress 0-1: long smootherstep fades with a
    /// held middle, so a ring is never visibly born or killed.
    private static func ringFade(_ p: Double) -> Double {
        smootherstep(p / 0.22) * (1 - smootherstep((p - 0.68) / 0.32))
    }

    private static func smootherstep(_ x: Double) -> Double {
        let t = min(1, max(0, x))
        return t * t * t * (t * (t * 6 - 15) + 10)
    }

    /// A past frame's rings, lighter than `drawRing`: each ring's petal
    /// outlines and note blooms as one path apiece in the ring's color, so
    /// the rings leave a soft trail as they drift out. Uses the same eased
    /// radius, fade and mirror lean as the live rings, or the ghosts would
    /// sit a visible step away from the frame they echo.
    private func drawRingEchoes(of echo: KaleidoscopeEcho, in glow: GraphicsContext, center: CGPoint, reach: CGFloat, scale s: CGFloat, sector: Double, palette: ThemePalette) {
        let frame = echo.frame
        let sway = 0.012 * sin(frame.breathTime * 2 * .pi / 11.0)
        let rotation = frame.rotation + echo.snare * sector * 0.16 + sway
        let breath = 1 + 0.018 * sin(frame.breathTime * 2 * .pi / 7.0) + 0.010 * sin(frame.breathTime * 2 * .pi / 13.0 + 1.7)
        let pump = breath * (1 + 0.028 * echo.kick + 0.018 * frame.flash)
        for ring in 0..<Self.ringCount {
            let progress = (frame.zoom + Double(ring) / Double(Self.ringCount)).truncatingRemainder(dividingBy: 1)
            let flight = Self.flightRadius(progress)
            let outer = reach * CGFloat(1.15 * flight * pump)
            guard outer > 6 * s else { continue }
            let inner = outer * 0.58
            let fade = Self.ringFade(progress)
            guard fade > 0.02 else { continue }
            var outlines = Path()
            var bars = Path()
            for k in 0..<Self.sectors {
                let mid = rotation + Double(k) * sector
                outlines.addPath(wedgePath(center: center, mid: mid, inner: inner, outer: outer, halfInner: sector * 0.44, halfOuter: sector * 0.30))
                let slant = (k % 2 == 0 ? 1.0 : -1.0) * sector * 0.05
                bars.move(to: point(center: center, angle: mid - slant, radius: inner * 0.94))
                bars.addLine(to: point(center: center, angle: mid + slant, radius: inner + (outer - inner) * CGFloat(0.60 + 0.30 * frame.wedgeEnergies[k])))
            }
            let color = palette.sample((progress * 0.45 + frame.colorCycle).truncatingRemainder(dividingBy: 1)).color
            let alpha = min(1, fade * (0.38 + 0.30 * frame.energy + 0.20 * frame.flash))
            glow.stroke(outlines, with: .color(color.opacity(alpha * 0.55)), style: StrokeStyle(lineWidth: (0.9 + 0.9 * flight) * s, lineCap: .round, lineJoin: .round))
            glow.stroke(bars, with: .color(color.opacity(alpha * 0.40)), style: StrokeStyle(lineWidth: (3.2 + 4.5 * flight) * s, lineCap: .round))
        }
    }

    /// A soft center flower where every ray meets, warming with the eased
    /// kick and the rate-limited beat glow. A flower, not a spiky star:
    /// shallow valleys and curved petals read calm at any size.
    private func drawCenter(in glow: GraphicsContext, center: CGPoint, reach: CGFloat, scale s: CGFloat, rotation: Double, frame: KaleidoscopeFrame, accents: KaleidoscopeDrumAccents, palette: ThemePalette) {
        let swell = 1 + 0.16 * frame.flash + 0.12 * accents.kick + 0.08 * frame.energy
        let outer = reach * CGFloat(0.070 * swell)
        let halo = outer * 3.6
        let color = palette.sample(frame.colorCycle).towardWhite(0.30).color
        glow.fill(
            Path(ellipseIn: CGRect(x: center.x - halo, y: center.y - halo, width: halo * 2, height: halo * 2)),
            with: .radialGradient(Gradient(stops: [
                .init(color: color.opacity(0.28 + 0.14 * frame.flash), location: 0),
                .init(color: color.opacity(0.10 + 0.05 * frame.flash), location: 0.45),
                .init(color: .clear, location: 1),
            ]), center: center, startRadius: 0, endRadius: halo)
        )
        let flower = starPath(center: center, outer: outer, inner: outer * 0.58, rotation: rotation)
        glow.stroke(flower, with: .color(color.opacity(0.30)), style: StrokeStyle(lineWidth: 8 * s, lineCap: .round, lineJoin: .round))
        glow.fill(flower, with: .color(.white.opacity(min(1, 0.78 + 0.14 * frame.flash))))
        let core = outer * 0.32
        glow.fill(Path(ellipseIn: CGRect(x: center.x - core, y: center.y - core, width: core * 2, height: core * 2)), with: .radialGradient(Gradient(colors: [.white, .white.opacity(0.55)]), center: center, startRadius: 0, endRadius: core))
    }

    private func point(center: CGPoint, angle: Double, radius: CGFloat) -> CGPoint {
        CGPoint(x: center.x + CGFloat(cos(angle)) * radius, y: center.y + CGFloat(sin(angle)) * radius)
    }

    /// A petal: gently bowed sides and a rounded outer lip, built from
    /// quadratic curves whose controls sit just outside the straight
    /// trapezoid, so the mandala reads organic instead of machined.
    private func wedgePath(center: CGPoint, mid: Double, inner: CGFloat, outer: CGFloat, halfInner: Double, halfOuter: Double) -> Path {
        let innerL = point(center: center, angle: mid - halfInner, radius: inner)
        let outerL = point(center: center, angle: mid - halfOuter, radius: outer)
        let tip = point(center: center, angle: mid, radius: outer * 1.05)
        let outerR = point(center: center, angle: mid + halfOuter, radius: outer)
        let innerR = point(center: center, angle: mid + halfInner, radius: inner)
        let belly = (inner + outer) / 2
        let ctrlL = point(center: center, angle: mid - (halfInner + halfOuter) / 2 * 1.06, radius: belly)
        let ctrlR = point(center: center, angle: mid + (halfInner + halfOuter) / 2 * 1.06, radius: belly)
        let lipL = point(center: center, angle: mid - halfOuter * 0.55, radius: outer * 1.06)
        let lipR = point(center: center, angle: mid + halfOuter * 0.55, radius: outer * 1.06)
        let sillL = point(center: center, angle: mid - halfInner * 0.55, radius: inner * 0.97)
        let sillR = point(center: center, angle: mid + halfInner * 0.55, radius: inner * 0.97)
        let sill = point(center: center, angle: mid, radius: inner * 0.94)
        var path = Path()
        path.move(to: innerL)
        path.addQuadCurve(to: outerL, control: ctrlL)
        path.addQuadCurve(to: tip, control: lipL)
        path.addQuadCurve(to: outerR, control: lipR)
        path.addQuadCurve(to: innerR, control: ctrlR)
        path.addQuadCurve(to: sill, control: sillR)
        path.addQuadCurve(to: innerL, control: sillL)
        path.closeSubpath()
        return path
    }

    /// The center flower: alternating petal tips and shallow valleys
    /// joined by quadratic curves bowing through their midpoints.
    private func starPath(center: CGPoint, outer: CGFloat, inner: CGFloat, rotation: Double) -> Path {
        let count = Self.sectors * 2
        var vertices: [CGPoint] = []
        vertices.reserveCapacity(count)
        for i in 0..<count {
            let angle = rotation + Double(i) * .pi / Double(Self.sectors)
            vertices.append(point(center: center, angle: angle, radius: i % 2 == 0 ? outer : inner))
        }
        var path = Path()
        for i in 0..<count {
            let a = vertices[i]
            let b = vertices[(i + 1) % count]
            let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            // Bow each edge a touch outward from the center.
            let control = CGPoint(x: center.x + (mid.x - center.x) * 1.12, y: center.y + (mid.y - center.y) * 1.12)
            if i == 0 { path.move(to: a) }
            path.addQuadCurve(to: b, control: control)
        }
        path.closeSubpath()
        return path
    }
}

/// One frame's drum accents, already scaled by the reactivity, each 0-1.
private struct KaleidoscopeDrumAccents {
    var kick: Double
    var snare: Double
    var hat: Double
    /// Picks which petal tips dust on the current hat.
    var hatHits: DrumHits
}

/// One past frame for the afterglow trail, with the drum accents that move
/// the rings (the kick's swell, the snare's mirror lean).
private struct KaleidoscopeEcho {
    var frame: KaleidoscopeFrame
    var kick: Double
    var snare: Double
}

/// Immutable draw inputs for one frame, advanced by `KaleidoscopeSystem`.
/// Every value musical is already smoothed; the drawing never sees a
/// raw per-frame audio step.
private struct KaleidoscopeFrame {
    var rotation = 0.0
    /// Total zoom cycles; rings take the fractional part per ring offset.
    var zoom = 0.0
    /// Slow 0-1 cycle through the theme gradient.
    var colorCycle = 0.0
    /// Smoothed broadband level, 0-1.
    var energy = 0.0
    /// Smoothed low band, 0-1.
    var bass = 0.0
    /// Rate-limited beat glow, eased in and out, scaled by beat reactivity.
    var flash = 0.0
    /// Smoothed note energy per petal, bass to treble around the mandala.
    var wedgeEnergies = [Double](repeating: 0, count: 8)
    /// Petal carrying the loudest spectrum band right now.
    var peakWedge = 0
    /// 0-1 glow per petal, eased toward 1 for `peakWedge` and 0 elsewhere,
    /// so the highlight melts from petal to petal instead of switching.
    var peakGlows = [Double](repeating: 0, count: 8)
    /// Seconds of active drift, for the idle breath and sway.
    var breathTime = 0.0
}

/// Eases the raw drum pulses (instant attack, fast exponential fall)
/// into swells: a short ease-in so nothing steps on the hit frame, then
/// a long sigh out. A class so it can advance inside a `TimelineView`
/// update without invalidating SwiftUI state.
private final class KaleidoscopeAccentSmoother {
    private var kick = 0.0
    private var snare = 0.0
    private var hat = 0.0
    private var lastTime: TimeInterval?

    func advance(to now: TimeInterval, kick kickTarget: Double, snare snareTarget: Double, hat hatTarget: Double, isActive: Bool) -> (kick: Double, snare: Double, hat: Double) {
        let dt = lastTime.map { min(0.1, max(0, now - $0)) } ?? 1.0 / 60
        lastTime = now
        guard isActive, dt > 0 else { return (kick, snare, hat) }
        kick = Self.follow(kick, toward: kickTarget, dt: dt, attack: 0.045, release: 0.32)
        snare = Self.follow(snare, toward: snareTarget, dt: dt, attack: 0.055, release: 0.38)
        hat = Self.follow(hat, toward: hatTarget, dt: dt, attack: 0.035, release: 0.18)
        return (kick, snare, hat)
    }

    private static func follow(_ value: Double, toward target: Double, dt: TimeInterval, attack: TimeInterval, release: TimeInterval) -> Double {
        let tau = target > value ? attack : release
        return value + (target - value) * (1 - exp(-dt / tau))
    }
}

/// The mandala's motion and note state: beat-synced rotation and zoom,
/// smoothed per-petal spectrum energies with neighbour bloom, a smoothed
/// level and bass, and a beat glow held to the strobe cap. Raw audio
/// values only ever appear as targets for the followers — that is the
/// whole smoothness story: every step the audio side publishes becomes
/// an ease by the time the drawing sees it. A class so it can advance
/// inside a `TimelineView` update without invalidating SwiftUI state.
private final class KaleidoscopeSystem {
    private static let wedgeCount = 8
    /// One full turn every 48 beats once synced to the tempo.
    private static let rotationPerBeat = 2 * Double.pi / 48
    private static let flashDecay: TimeInterval = 0.38
    private static let flashAttack: TimeInterval = 0.08
    private static let flashRelease: TimeInterval = 0.38
    private static let bassAttack: TimeInterval = 0.09
    private static let bassRelease: TimeInterval = 0.65
    private static let energyAttack: TimeInterval = 0.12
    private static let energyRelease: TimeInterval = 0.55
    private static let wedgeAttack: TimeInterval = 0.14
    private static let wedgeRelease: TimeInterval = 0.38
    private static let peakGlowTime: TimeInterval = 0.18
    /// Share of each petal's bloom borrowed from each neighbour.
    private static let neighbourBloom = 0.22

    private let rotationPhase = BeatSyncedPhase()
    private let zoomPhase = BeatSyncedPhase()
    private var wedgeEnergies = [Double](repeating: 0, count: wedgeCount)
    private var peakGlows = [Double](repeating: 0, count: wedgeCount)
    private var bass = 0.0
    private var energy = 0.0
    private var flashLevel = 0.0
    private var flashTime: TimeInterval = -.infinity
    private var flashStrength = 0.0
    private var lastBeatCount: Int?
    private var lastTime: TimeInterval?
    private var colorPhase = 0.0
    private var breathTime = 0.0
    private var snapshot = KaleidoscopeFrame()

    private static func follow(_ value: Double, toward target: Double, dt: TimeInterval, attack: TimeInterval, release: TimeInterval) -> Double {
        let tau = target > value ? attack : release
        return value + (target - value) * (1 - exp(-dt / tau))
    }

    func advance(to time: TimeInterval, now: TimeInterval, beat: BeatAnalysis, spectrum: [CGFloat], volume: Double, sensitivity: Double, beatReactivity: Double, isActive: Bool) -> KaleidoscopeFrame {
        // Clamped so resuming after a pause continues instead of jumping.
        let dt = lastTime.map { min(0.1, max(0, time - $0)) } ?? 1.0 / 60
        lastTime = time
        guard isActive, dt > 0 else { return snapshot }

        // Smoothed level first: the cruise speeds below follow this, never
        // the raw volume, whose per-publish steps used to jitter the
        // rotation and zoom rates frame to frame.
        energy = Self.follow(energy, toward: min(1, max(0, volume)), dt: dt, attack: Self.energyAttack, release: Self.energyRelease)
        breathTime += dt
        let synced = beat.bpm > 0 ? beatReactivity : 0
        let rotation = rotationPhase.advance(
            to: time,
            wallRate: 0.055 + 0.07 * energy,
            gridPhase: beat.clock.beatPhase(at: now),
            gridRate: Self.rotationPerBeat,
            nominalGridSpeed: beat.clock.beatsPerSecond,
            reactivity: synced
        )
        // One slow zoom cycle per two bars: a ring drifts from the center
        // past the corners over eight beats instead of flying in four.
        let zoom = zoomPhase.advance(
            to: time,
            wallRate: 0.035 + 0.08 * energy,
            gridPhase: beat.clock.barPhase(at: now),
            gridRate: 0.5,
            nominalGridSpeed: beat.clock.beatsPerSecond / 4,
            reactivity: synced
        )

        // Beat glow, accepting a new beat only past the strobe cap, then
        // eased so even an accepted beat blooms instead of flashing.
        if let lastBeatCount, beat.beatCount != lastBeatCount,
           beat.lastBeatTime - flashTime >= PerformanceState.strobeMinimumInterval {
            flashTime = beat.lastBeatTime
            flashStrength = Double(beat.beatStrength)
        }
        lastBeatCount = beat.beatCount
        let rawFlash = exp(-max(0, now - flashTime) / Self.flashDecay) * (0.4 + 0.6 * flashStrength)
        flashLevel = Self.follow(flashLevel, toward: rawFlash, dt: dt, attack: Self.flashAttack, release: Self.flashRelease)

        let bassTarget = Double(min(1, max(0, beat.bassEnvelope(at: now))))
        bass = Self.follow(bass, toward: bassTarget, dt: dt, attack: Self.bassAttack, release: Self.bassRelease)

        // Notes: petal k owns spectrum slice k, bass to treble. Each petal
        // eases toward its slice (soft attack, slower release), then blooms
        // into its neighbours so a note lights a region, not one hard petal.
        let spectrumGain = 0.6 + 0.4 * min(2.2, max(0.3, sensitivity))
        var targets = [Double](repeating: 0, count: Self.wedgeCount)
        var peakWedge = snapshot.peakWedge
        var peakLevel = -1.0
        for k in 0..<Self.wedgeCount {
            let lower = k * spectrum.count / Self.wedgeCount
            let upper = max(lower + 1, (k + 1) * spectrum.count / Self.wedgeCount)
            var target = 0.0
            if !spectrum.isEmpty, upper > lower {
                var sum: CGFloat = 0
                for b in lower..<min(upper, spectrum.count) { sum += spectrum[b] }
                target = min(1, Double(sum) / Double(min(upper, spectrum.count) - lower) * spectrumGain * 1.6)
            }
            targets[k] = target
            if target > peakLevel { peakLevel = target; peakWedge = k }
        }
        for k in 0..<Self.wedgeCount {
            let left = targets[(k + Self.wedgeCount - 1) % Self.wedgeCount]
            let right = targets[(k + 1) % Self.wedgeCount]
            let bloomed = min(1, targets[k] * (1 - Self.neighbourBloom) + (left + right) / 2 * Self.neighbourBloom + targets[k] * Self.neighbourBloom * 0.5)
            wedgeEnergies[k] = Self.follow(wedgeEnergies[k], toward: bloomed, dt: dt, attack: Self.wedgeAttack, release: Self.wedgeRelease)
            let glowTarget = k == peakWedge ? 1.0 : 0.0
            peakGlows[k] += (glowTarget - peakGlows[k]) * (1 - exp(-dt / Self.peakGlowTime))
        }

        colorPhase += dt * (0.012 + 0.020 * energy + 0.025 * flashLevel)
        snapshot = KaleidoscopeFrame(
            rotation: rotation,
            zoom: zoom,
            colorCycle: colorPhase.truncatingRemainder(dividingBy: 1),
            energy: energy,
            bass: bass,
            flash: beatReactivity * flashLevel,
            wedgeEnergies: wedgeEnergies,
            peakWedge: peakWedge,
            peakGlows: peakGlows,
            breathTime: breathTime
        )
        return snapshot
    }
}

/// The theme's gradient as RGB for interpolation, skipping near-black stops
/// that would vanish on the dark stage. Shared by the Kaleidoscope and Tunnel modes.
struct ThemePalette {
    struct RGB {
        var r: Double
        var g: Double
        var b: Double

        var color: Color { Color(red: r, green: g, blue: b) }

        func towardWhite(_ amount: Double) -> RGB {
            RGB(r: r + (1 - r) * amount, g: g + (1 - g) * amount, b: b + (1 - b) * amount)
        }
    }

    let stops: [RGB]

    init(theme: ColorTheme) {
        let colors: [RGB] = theme.gradient.compactMap { color in
            guard let c = NSColor(color).usingColorSpace(.sRGB) else { return nil }
            return RGB(r: Double(c.redComponent), g: Double(c.greenComponent), b: Double(c.blueComponent))
        }
        let vivid = colors.filter { 0.2126 * $0.r + 0.7152 * $0.g + 0.0722 * $0.b > 0.12 }
        stops = vivid.isEmpty ? [RGB(r: 1, g: 1, b: 1)] : vivid
    }

    /// The gradient at `u` in 0...1.
    func sample(_ u: Double) -> RGB {
        guard stops.count > 1 else { return stops[0] }
        let position = min(1, max(0, u)) * Double(stops.count - 1)
        let lower = min(stops.count - 2, Int(position))
        let f = position - Double(lower)
        let a = stops[lower]
        let b = stops[lower + 1]
        return RGB(r: a.r + (b.r - a.r) * f, g: a.g + (b.g - a.g) * f, b: a.b + (b.b - a.b) * f)
    }
}

#Preview {
    KaleidoscopeVisualizerView(spectrum: Array(repeating: 0.5, count: 64), volume: 0.6, theme: .aurora, sensitivity: 1.0)
        .frame(width: 500, height: 500)
        .background(Color.black)
}



