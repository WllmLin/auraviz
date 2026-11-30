import SwiftUI

struct CircularVisualizerView: View {
    var spectrum: [CGFloat]
    var volume: CGFloat
    var theme: ColorTheme
    var sensitivity: Double
    var framesPerSecond: Int = 30
    var isActive: Bool = true
    var beat = BeatAnalysis()
    /// 0 keeps the volume-only look; 1 applies the full beat effects.
    var beatReactivity: Double = 0
    /// Kicks fire the shockwave, snares flare the rim, hats twinkle the LED ring.
    var drumReactivity = DrumReactivity.off
    /// 0-1: how long the bar tips' afterglow streaks trail.
    var afterglow: Double = 0

    @State private var barRotation = BeatSyncedPhase()
    /// Recent bar lengths and rotation, for the tips' afterglow streaks.
    @State private var trail = AfterglowTrail<CircleBars>()

    private static let barCount = 72

    var body: some View {
        let palette = NeonPalette(theme: theme)
        TimelineView(.animation(minimumInterval: 1.0 / Double(max(1, framesPerSecond)), paused: !isActive)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let now = BeatClock.time(for: timeline.date)
            let beatAge = beat.beatAge(at: now)
            let flash = beatFlash(at: now)
            let beatPhase = beat.clock.beatPhase(at: now)
            // One full turn per 4 bars at full reactivity.
            let rotation = barRotation.advance(
                to: t,
                wallRate: 0.18,
                gridPhase: beat.clock.barPhase(at: now),
                gridRate: .pi / 2,
                nominalGridSpeed: beat.clock.beatsPerSecond / 4,
                reactivity: beatReactivity
            )
            let punch = beatPunch(age: beatAge)
            let glowBoost = beatGlow(at: now, age: beatAge)
            let drums = drumAccents(at: now)
            // Kick-driven breathing; a gentler volume swell keeps the
            // detailed core readable instead of constantly resizing.
            let pulse = 1.0 + Double(volume) * 0.18 + flash * 0.06 + punch + sin(t*2.2)*0.015
            let bars = CircleBars(
                rotation: rotation,
                pulse: pulse,
                amplitudes: (0..<Self.barCount).map { circularAmplitude(at: $0, barCount: Self.barCount) }
            )
            let echoes = trail.update(bars, at: now, amount: afterglow, isActive: isActive)
            Canvas { context, size in
                let w = size.width
                let h = size.height
                let center = CGPoint(x: w/2, y: h/2)
                let s = size.visualizerScale
                // Fit the whole composition (core + bars + orbit + ticks) inside
                // the smaller dimension so the circle is never clipped top/bottom.
                let available = min(w, h) / 2 - 18 * s
                guard available > 40 else { return }
                let baseRadius = available * 0.38
                let radius = baseRadius * pulse

                // soft glow behind
                let glowRadius = min(radius * 2.2, available * 1.05)
                let glowGradient = Gradient(colors: theme.gradient.map { $0.opacity(0.35 + 0.3 * glowBoost) } + [Color.clear])
                let glowRect = CGRect(x: center.x - glowRadius, y: center.y - glowRadius, width: glowRadius*2, height: glowRadius*2)
                context.fill(Path(ellipseIn: glowRect), with: .radialGradient(glowGradient, center: center, startRadius: radius, endRadius: glowRadius))

                drawNeonCore(in: context, center: center, radius: radius, baseRadius: baseRadius, scale: s, time: t, beatPhase: beatPhase, flash: flash, glowBoost: glowBoost, drums: drums, palette: palette)

                drawAfterglow(in: context, echoes: echoes, live: bars, center: center, available: available, baseRadius: baseRadius, scale: s)

                // radial bars
                let count = Self.barCount
                for i in 0..<count {
                    let angle = (Double(i)/Double(count) * 2 * .pi) - .pi/2 + rotation
                    let amp = bars.amplitudes[i]
                    let (innerR, outerR) = barSpan(of: i, in: bars, available: available, baseRadius: baseRadius, scale: s)
                    let x1 = center.x + cos(angle) * innerR
                    let y1 = center.y + sin(angle) * innerR
                    let x2 = center.x + cos(angle) * outerR
                    let y2 = center.y + sin(angle) * outerR

                    // color per bar based on amplitude + index
                    let hueShift = Double(i)/Double(count)
                    let ampBoost = Double(amp)
                    let baseColor = theme.gradient[Int((hueShift*Double(theme.gradient.count-1)).rounded())]
                    // interpolate brightness with amp
                    let col = baseColor.opacity(0.75 + ampBoost*0.25)

                    var path = Path()
                    path.move(to: CGPoint(x: x1, y: y1))
                    path.addLine(to: CGPoint(x: x2, y: y2))
                    // glow
                    context.stroke(path, with: .color(col.opacity(0.22)), lineWidth: 9 * s)
                    context.stroke(path, with: .color(col), lineWidth: 3.2 * s)
                    // tip dot
                    let tipSize = (3.2 + CGFloat(amp)*3.0) * s
                    let tipRect = CGRect(x: x2 - tipSize/2, y: y2 - tipSize/2, width: tipSize, height: tipSize)
                    context.fill(Path(ellipseIn: tipRect), with: .color(.white.opacity(0.95)))
                    context.fill(Path(ellipseIn: tipRect.insetBy(dx: -2 * s, dy: -2 * s)), with: .color(col.opacity(0.35)))
                }

                // outer thin orbit ring — pinned just inside the view edge
                let orbitR = available - 8 * s
                let orbitPath = Path(ellipseIn: CGRect(x: center.x - orbitR, y: center.y - orbitR, width: orbitR*2, height: orbitR*2))
                context.stroke(orbitPath, with: .color(.white.opacity(0.08)), lineWidth: 0.8 * s)
                // ticks
                for i in 0..<count {
                    if i % 6 != 0 { continue }
                    let angle = Double(i)/Double(count) * 2 * Double.pi - Double.pi/2
                    let r1 = orbitR + 2 * s
                    let r2 = orbitR + (4 + Double(volume)*2) * s
                    let x1 = center.x + cos(angle)*r1
                    let y1 = center.y + sin(angle)*r1
                    let x2 = center.x + cos(angle)*r2
                    let y2 = center.y + sin(angle)*r2
                    var p = Path()
                    p.move(to: CGPoint(x: x1, y: y1))
                    p.addLine(to: CGPoint(x:x2, y:y2))
                    context.stroke(p, with: .color(.white.opacity(0.18)), lineWidth: s)
                }

                // volume ring arc at bottom? show volume text
            }
        }
        .background(Color.clear)
    }

    /// Bar `i`'s inner and outer radius in `bars`, on a stage with
    /// `available` points from the center to the composition's edge.
    private func barSpan(of i: Int, in bars: CircleBars, available: Double, baseRadius: Double, scale s: Double) -> (inner: Double, outer: Double) {
        let innerR = baseRadius * bars.pulse + 6 * s
        let amp = i < bars.amplitudes.count ? Double(bars.amplitudes[i]) : 0
        // Clamp so high sensitivity saturates instead of clipping.
        let maxLen = max(8 * s, available - innerR - 12 * s)
        let len = min(available * 0.42 * amp * sensitivity * 0.95 + 6 * s, maxLen)
        return (innerR, innerR + len)
    }

    /// Where a bar has pulled back from, a streak in its color glows from
    /// the live tip out to where the tip was, at the angle it was at, with a
    /// fading ghost of the tip dot, so falling bars and the ring's turn
    /// leave light behind. Bars that held or grew leave nothing. Drawn
    /// behind the live bars.
    private func drawAfterglow(in context: GraphicsContext, echoes: [AfterglowEcho<CircleBars>], live: CircleBars, center: CGPoint, available: Double, baseRadius: Double, scale s: Double) {
        guard !echoes.isEmpty, !theme.gradient.isEmpty else { return }
        let count = Self.barCount
        let liveOuter = (0..<count).map { barSpan(of: $0, in: live, available: available, baseRadius: baseRadius, scale: s).outer }
        // Bars share a few colors, so the streaks batch by color.
        let colorCount = theme.gradient.count
        for echo in echoes {
            var streaks = [Path](repeating: Path(), count: colorCount)
            var tips = Path()
            for i in 0..<count {
                let outer = barSpan(of: i, in: echo.frame, available: available, baseRadius: baseRadius, scale: s).outer
                guard outer > liveOuter[i] + s else { continue }
                let angle = (Double(i) / Double(count) * 2 * .pi) - .pi / 2 + echo.frame.rotation
                let direction = CGPoint(x: cos(angle), y: sin(angle))
                let from = CGPoint(x: center.x + direction.x * liveOuter[i], y: center.y + direction.y * liveOuter[i])
                let to = CGPoint(x: center.x + direction.x * outer, y: center.y + direction.y * outer)
                let colorIndex = Int((Double(i) / Double(count) * Double(colorCount - 1)).rounded())
                streaks[colorIndex].move(to: from)
                streaks[colorIndex].addLine(to: to)
                let tip = 3.2 * s
                tips.addEllipse(in: CGRect(x: to.x - tip / 2, y: to.y - tip / 2, width: tip, height: tip))
            }
            var glow = context
            glow.opacity = echo.fade
            for (index, streak) in streaks.enumerated() where !streak.isEmpty {
                let color = theme.gradient[index]
                glow.stroke(streak, with: .color(color.opacity(0.18)), lineWidth: 9 * s)
                glow.stroke(streak, with: .color(color.opacity(0.7)), lineWidth: 3.2 * s)
            }
            if !tips.isEmpty {
                glow.fill(tips, with: .color(.white.opacity(0.6)))
            }
        }
    }

    private func beatFlash(at time: TimeInterval) -> Double {
        isActive ? beat.flash(at: time) : 0
    }

    /// Radius punch on each beat: up to +8% at full reactivity, easing back
    /// out over ~150 ms.
    private func beatPunch(age: TimeInterval) -> Double {
        guard isActive, age < 0.15 else { return 0 }
        let p = age / 0.15
        return beatReactivity * 0.08 * (0.6 + 0.4 * Double(beat.beatStrength)) * (1 - p) * (1 - p)
    }

    /// Brief glow boost after each beat, as bright as the bass hit.
    private func beatGlow(at time: TimeInterval, age: TimeInterval) -> Double {
        guard isActive else { return 0 }
        return beatReactivity * Double(beat.bassEnvelope(at: time)) * exp(-age / 0.2)
    }

    private func drumAccents(at time: TimeInterval) -> CircleDrumAccents {
        guard isActive else { return CircleDrumAccents() }
        let amount = drumReactivity.scaled(by: beatReactivity)
        return CircleDrumAccents(
            kickAge: beat.kick.hitAge(at: time),
            kickStrength: Double(beat.kick.strength),
            kick: amount.kick,
            snare: amount.snare * beat.snare.pulse(at: time),
            hat: amount.hat * beat.hat.pulse(at: time),
            hatHits: beat.hat
        )
    }

    /// LED-tunnel core: tempo-synced rings flowing out of a bright eye, a
    /// spectrum-driven dot meter, a segmented LED ring that twinkles on hats
    /// and a white-hot neon rim that flares on every snare, with a shockwave
    /// out to it on every kick.
    private func drawNeonCore(in context: GraphicsContext, center: CGPoint, radius: Double, baseRadius: Double, scale s: Double, time t: Double, beatPhase: Double, flash: Double, glowBoost: Double, drums: CircleDrumAccents, palette: NeonPalette) {
        func circle(_ r: Double) -> Path {
            Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r*2, height: r*2))
        }
        var glow = context
        glow.blendMode = .plusLighter
        let energy = Double(min(1, max(0, volume)))

        // dark lens so the neon reads against the aurora background
        context.fill(circle(radius), with: .radialGradient(Gradient(colors: [Color.black.opacity(0.35), Color.black.opacity(0.6)]), center: center, startRadius: 0, endRadius: radius))

        // tunnel rings — one ring is born per beat and accelerates outward
        let ringCount = 6
        let tunnelInner = radius * 0.08
        let tunnelOuter = radius * 0.50
        for k in 0..<ringCount {
            let p = ((Double(k) + beatPhase) / Double(ringCount)).truncatingRemainder(dividingBy: 1)
            let r = tunnelInner + (tunnelOuter - tunnelInner) * p * p
            let fade = sin(p * .pi)
            glow.stroke(circle(r), with: .color(palette.tunnel(p).opacity(fade * (0.35 + 0.25 * energy + 0.4 * flash))), lineWidth: (0.8 + 2.2 * p) * s)
        }
        // dashed boundary of the tunnel, crawling slowly
        context.stroke(circle(radius * 0.52), with: .color(.white.opacity(0.22)), style: StrokeStyle(lineWidth: s, dash: [2 * s, 4 * s], dashPhase: t * 6 * s))

        // bright eye
        let eyeR = radius * (0.045 + 0.035 * flash)
        glow.fill(circle(eyeR * 3.5), with: .radialGradient(Gradient(colors: [palette.hot.opacity(0.7), Color.clear]), center: center, startRadius: 0, endRadius: eyeR * 3.5))
        context.fill(circle(eyeR), with: .color(.white.opacity(0.95)))

        // kick shockwave from the eye to the rim
        let shockDuration = 0.4
        if drums.kick > 0 && drums.kickAge < shockDuration {
            let p = drums.kickAge / shockDuration
            let r = radius * (0.10 + 0.86 * (1 - pow(1 - p, 3)))
            let alpha = (1 - p) * (0.3 + 0.6 * drums.kickStrength) * min(1, 1.4 * drums.kick)
            glow.stroke(circle(r), with: .color(palette.rim.opacity(alpha)), lineWidth: (1 + 3 * (1 - p)) * s)
        }

        // dot meter — three rows per column light up from the inside out with
        // that column's frequency energy; a gap every 8th column segments it
        let dotSize = max(1.6, radius * 0.028)
        let columns = dotCount(circleRadius: baseRadius * 0.64, spacing: 6 * s, range: 36...120)
        let gridRotation = -t * 0.12
        var litDots = Path()
        var dimDots = Path()
        for c in 0..<columns where c % 8 != 7 {
            let amp = Double(circularAmplitude(at: c, barCount: columns)) * sensitivity
            let angle = Double(c) / Double(columns) * 2 * .pi + gridRotation
            for row in 0..<3 {
                let rr = radius * (0.58 + 0.065 * Double(row))
                let rect = CGRect(x: center.x + cos(angle) * rr - dotSize/2, y: center.y + sin(angle) * rr - dotSize/2, width: dotSize, height: dotSize)
                if amp > 0.3 + 0.2 * Double(row) {
                    litDots.addEllipse(in: rect)
                } else {
                    dimDots.addEllipse(in: rect)
                }
            }
        }
        context.fill(dimDots, with: .color(palette.grid.opacity(0.16)))
        glow.fill(litDots, with: .color(palette.grid.opacity(0.95)))

        context.stroke(circle(radius * 0.78), with: .color(.white.opacity(0.18)), lineWidth: 0.8 * s)

        // segmented LED ring — brightness bucketed so each level is one fill
        let ledR = radius * 0.86
        let ledCount = dotCount(circleRadius: baseRadius * 0.86, spacing: 5.5 * s, range: 48...180)
        let ledRotation = t * 0.2
        let ledSize = max(1.8, radius * 0.032)
        var ledLevels = Array(repeating: Path(), count: 4)
        var hotCores = Path()
        var twinkles = Path()
        let twinkleSize = ledSize * 1.6
        for i in 0..<ledCount where i % 6 != 5 {
            let amp = min(1, Double(circularAmplitude(at: i, barCount: ledCount)) * sensitivity)
            let level = min(3, Int(amp * 4))
            let angle = Double(i) / Double(ledCount) * 2 * .pi + ledRotation
            let x = center.x + cos(angle) * ledR
            let y = center.y + sin(angle) * ledR
            ledLevels[level].addEllipse(in: CGRect(x: x - ledSize/2, y: y - ledSize/2, width: ledSize, height: ledSize))
            if level == 3 {
                hotCores.addEllipse(in: CGRect(x: x - ledSize/4, y: y - ledSize/4, width: ledSize/2, height: ledSize/2))
            }
            // Each hat lights a fresh scatter of about one LED in six.
            if drums.hat > 0.01 && drums.hatHits.scatter(i) < 0.16 {
                twinkles.addEllipse(in: CGRect(x: x - twinkleSize/2, y: y - twinkleSize/2, width: twinkleSize, height: twinkleSize))
            }
        }
        context.fill(ledLevels[0], with: .color(palette.led.opacity(0.18)))
        for level in 1...3 {
            glow.fill(ledLevels[level], with: .color(palette.led.opacity(0.25 + 0.25 * Double(level))))
        }
        glow.fill(hotCores, with: .color(.white.opacity(0.9)))
        if drums.hat > 0.01 {
            glow.fill(twinkles, with: .color(.white.opacity(min(1, drums.hat))))
        }

        context.stroke(circle(radius * 0.92), with: .color(palette.led.opacity(0.3)), lineWidth: 0.8 * s)

        // neon rim — stacked strokes fake a bloom around a white-hot line
        let rimPath = circle(radius * 0.97)
        let intensity = 0.55 + 0.3 * energy + 0.45 * flash + 0.6 * glowBoost + 0.7 * drums.snare
        glow.stroke(rimPath, with: .color(palette.rim.opacity(0.10 * intensity)), lineWidth: radius * 0.22)
        glow.stroke(rimPath, with: .color(palette.rim.opacity(0.22 * intensity)), lineWidth: radius * 0.10)
        glow.stroke(rimPath, with: .color(palette.rim.opacity(0.55 * intensity)), lineWidth: radius * 0.04)
        glow.stroke(rimPath, with: .color(.white.opacity(min(1, 0.6 + 0.4 * intensity))), lineWidth: max(1.2 * s, radius * 0.012))
    }

    /// Dot count for a ring, derived from the un-pulsed radius so the
    /// spectrum mapping stays stable while the core breathes.
    private func dotCount(circleRadius: Double, spacing: Double, range: ClosedRange<Int>) -> Int {
        min(range.upperBound, max(range.lowerBound, Int(2 * .pi * circleRadius / spacing)))
    }

    /// Folds the spectrum twice around the ring, then blends local frequency
    /// detail with the overall level. A frequency is therefore represented on
    /// opposite sides of the circle and every bar still responds to the beat.
    private func circularAmplitude(at index: Int, barCount: Int) -> CGFloat {
        guard !spectrum.isEmpty, barCount > 0 else { return 0 }

        let phase = Double(index) / Double(barCount) * 4.0
        let cycle = phase.truncatingRemainder(dividingBy: 2.0)
        let foldedPosition = cycle <= 1.0 ? cycle : 2.0 - cycle
        let spectrumPosition = foldedPosition * Double(spectrum.count - 1)
        let lowerIndex = Int(floor(spectrumPosition))
        let upperIndex = min(spectrum.count - 1, lowerIndex + 1)
        let fraction = CGFloat(spectrumPosition - Double(lowerIndex))
        let interpolated = spectrum[lowerIndex] * (1 - fraction) + spectrum[upperIndex] * fraction

        var neighborhood: CGFloat = 0
        var weightTotal: CGFloat = 0
        for offset in -2...2 {
            let sampleIndex = min(spectrum.count - 1, max(0, lowerIndex + offset))
            let weight = CGFloat(3 - abs(offset))
            neighborhood += spectrum[sampleIndex] * weight
            weightTotal += weight
        }
        neighborhood /= max(1, weightTotal)

        let detailedEnergy = max(interpolated, neighborhood * 0.9)
        let compressedEnergy = pow(min(1, max(0, detailedEnergy)), 0.72)
        let sharedPulse = min(1, max(0, volume))
        return min(1, compressedEnergy * 0.82 + sharedPulse * 0.30)
    }
}

/// One frame's radial bars for the afterglow trail: their turn, the core's
/// breathing that sets where they start, and each bar's amplitude, so they
/// can be redrawn at any stage size.
private struct CircleBars {
    var rotation: Double
    var pulse: Double
    var amplitudes: [CGFloat]
}

/// One frame's drum accents, already scaled by the reactivity.
private struct CircleDrumAccents {
    var kickAge: TimeInterval = .infinity
    var kickStrength = 0.0
    /// Shockwave reactivity.
    var kick = 0.0
    /// Rim flare, 0-1.
    var snare = 0.0
    /// LED twinkle, 0-1.
    var hat = 0.0
    /// Picks which LEDs twinkle on the current hat.
    var hatHits = DrumHits(instrument: .hat)
}

/// Neon roles picked from a theme: dark gradient stops (black, deep navy) are
/// skipped and the rest ranked by luminance, so the rim always gets the
/// brightest color.
private struct NeonPalette {
    private typealias RGB = (r: Double, g: Double, b: Double)

    let rim: Color
    let grid: Color
    let led: Color
    let hot: Color
    private let rimRGB: RGB
    private let hotRGB: RGB

    init(theme: ColorTheme) {
        let colors: [RGB] = theme.gradient.compactMap { color in
            guard let c = NSColor(color).usingColorSpace(.sRGB) else { return nil }
            return (Double(c.redComponent), Double(c.greenComponent), Double(c.blueComponent))
        }
        func luminance(_ c: RGB) -> Double { 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b }
        let ranked = colors.sorted { luminance($0) > luminance($1) }
        let bright = ranked.filter { luminance($0) > 0.2 }
        let vivid = bright.isEmpty ? (ranked.isEmpty ? [(1, 1, 1)] : ranked) : bright
        func color(_ c: RGB) -> Color { Color(red: c.r, green: c.g, blue: c.b) }

        rimRGB = vivid[0]
        hotRGB = (0.4 * rimRGB.r + 0.6, 0.4 * rimRGB.g + 0.6, 0.4 * rimRGB.b + 0.6)
        rim = color(rimRGB)
        grid = color(vivid[min(1, vivid.count - 1)])
        led = color(vivid[min(2, vivid.count - 1)])
        hot = color(hotRGB)
    }

    /// White-hot at the tunnel's center, fading into the rim color outward.
    func tunnel(_ p: Double) -> Color {
        Color(red: hotRGB.r + (rimRGB.r - hotRGB.r) * p,
              green: hotRGB.g + (rimRGB.g - hotRGB.g) * p,
              blue: hotRGB.b + (rimRGB.b - hotRGB.b) * p)
    }
}

#Preview {
    CircularVisualizerView(spectrum: Array(repeating: 0.5, count: 64), volume: 0.6, theme: .aurora, sensitivity: 1.0)
        .frame(width: 500, height: 500)
        .background(Color.black)
}
