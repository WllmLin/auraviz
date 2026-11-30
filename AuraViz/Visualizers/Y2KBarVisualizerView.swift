import SwiftUI

struct Y2KBarVisualizerView: View {
    var spectrum: [CGFloat]
    var volume: CGFloat
    var theme: ColorTheme
    var sensitivity: Double
    var isActive: Bool = true
    var beat = BeatAnalysis()
    /// 0 keeps the volume-only look; 1 applies the full beat effects.
    var beatReactivity: Double = 0
    /// Kicks bounce the bars, snares gloss the highlights, hats glint the caps.
    var drumReactivity = DrumReactivity.off
    /// 0-1: how long a falling bar's afterglow trails above it.
    var afterglow: Double = 0

    /// The gloss lights most of the stage, so it keeps to the strobe cap.
    @State private var snareGloss = RateLimitedDrumPulse()
    /// Recent bar heights, for the afterglow left where bars fell from.
    @State private var trail = AfterglowTrail<BarHeights>()

    var barCount: Int { 32 }

    var body: some View {
        // Ticks only to fade the beat and drum accents and the afterglow;
        // spectrum updates redraw on their own.
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !isActive || (beatReactivity <= 0 && afterglow <= 0))) { timeline in
            let now = BeatClock.time(for: timeline.date)
            let flash = isActive ? beatReactivity * beat.flash(at: now) : 0
            let drums = drumReactivity.scaled(by: beatReactivity)
            let gloss = snareGloss.advance(to: now, hits: beat.snare)
            let kick = isActive ? drums.kick * beat.kick.pulse(at: now) : 0
            let snare = isActive ? drums.snare * gloss : 0
            let hat = isActive ? drums.hat * beat.hat.pulse(at: now) : 0
            let heights = BarHeights(spectrum: spectrum, count: barCount, volume: volume, sensitivity: sensitivity, kick: kick)
            let echoes = trail.update(heights, at: now, amount: afterglow, isActive: isActive)
            Canvas { context, size in
                draw(in: context, size: size, heights: heights, echoes: echoes, flash: flash, kick: kick, snare: snare, hat: hat)
            }
        }
        .background(Color.clear)
    }

    private func draw(in context: GraphicsContext, size: CGSize, heights: BarHeights, echoes: [AfterglowEcho<BarHeights>], flash: Double, kick: Double, snare: Double, hat: Double) {
        let w = size.width
        let h = size.height
        let s = size.visualizerScale
        let topPadding = 18 * s
        let bottomPadding = 54 * s
        let visHeight = h - topPadding - bottomPadding
        let visTop = topPadding
        let gap = 6 * s
        let totalGap = gap * CGFloat(barCount + 1)
        let barW = (w - totalGap) / CGFloat(barCount)
        let maxBarH = visHeight * 0.92
        let baseY = visTop + visHeight

        // grid
        let gridColor = Color.white.opacity(0.07 + 0.14 * flash)
        var gridPath = Path()
        for y in stride(from: visTop, through: baseY, by: 28 * s) {
            gridPath.move(to: CGPoint(x: gap, y: y))
            gridPath.addLine(to: CGPoint(x: w - gap, y: y))
        }
        for x in stride(from: gap, through: w - gap, by: (w / 12)) {
            gridPath.move(to: CGPoint(x: x, y: visTop))
            gridPath.addLine(to: CGPoint(x: x, y: baseY))
        }
        context.stroke(gridPath, with: .color(gridColor), lineWidth: 0.7 * s)
        let frameRect = CGRect(x: gap/2, y: visTop - 8 * s, width: w - gap, height: visHeight + 16 * s)
        let framePath = Path(roundedRect: frameRect, cornerRadius: 14 * s)
        context.stroke(framePath, with: .color(.white.opacity(0.12)), lineWidth: s)
        context.fill(framePath, with: .color(.black.opacity(0.18)))

        let grad = Gradient(colors: theme.gradient)
        drawAfterglow(in: context, echoes: echoes, live: heights, gradient: grad, gap: gap, barW: barW, maxBarH: maxBarH, baseY: baseY, scale: s)

        let gloss = max(flash, snare)
        var glints = Path()
        for i in 0..<barCount {
            let barH = heights.height(of: i, maxBarH: maxBarH, scale: s)
            let x = gap + CGFloat(i) * (barW + gap)
            let y = baseY - barH
            let barRect = CGRect(x: x, y: y, width: barW, height: barH)
            let barPath = Path(roundedRect: barRect, cornerRadius: barW*0.32)
            // bar fill
            context.fill(barPath, with: .linearGradient(grad, startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x, y: baseY)))
            // highlight
            let hiH = barH * 0.38
            let hiRect = CGRect(x: x + s, y: y + s, width: barW - 2 * s, height: hiH)
            let hiPath = Path(roundedRect: hiRect, cornerRadius: barW*0.22)
            context.fill(hiPath, with: .linearGradient(Gradient(colors: [.white.opacity(0.62 + 0.38 * gloss), .white.opacity(0.14 + 0.3 * gloss), .clear]), startPoint: CGPoint(x:x, y:y), endPoint: CGPoint(x:x, y:y+hiH)))
            var edge = Path()
            edge.move(to: CGPoint(x: x + s, y: y + 2 * s))
            edge.addLine(to: CGPoint(x: x + s, y: y + barH - 2 * s))
            context.stroke(edge, with: .color(.white.opacity(0.22)), lineWidth: s)
            if barH > 12 * s {
                let peakH = 4 * s
                let peakY = y - 8 * s
                let peakRect = CGRect(x: x, y: max(visTop - 4 * s, peakY), width: barW, height: peakH)
                let capGrad = Gradient(colors: [.white, Color(white:0.85), .white])
                let capPath = Path(roundedRect: peakRect, cornerRadius: 2 * s)
                context.fill(capPath, with: .linearGradient(capGrad, startPoint: CGPoint(x:x, y: peakY), endPoint: CGPoint(x:x+barW, y: peakY)))
                context.stroke(capPath, with: .color(.white.opacity(0.5)), lineWidth: 0.6 * s)
                // Each hat glints a fresh scatter of caps, more toward the treble end.
                if hat > 0.01 && beat.hat.scatter(i) < 0.12 + 0.4 * Double(i) / Double(barCount) {
                    glints.addRoundedRect(in: peakRect.insetBy(dx: -3 * s, dy: -3 * s), cornerSize: CGSize(width: 4 * s, height: 4 * s))
                }
            }
            // reflection
            let reflH = barH * 0.42
            let reflTop = baseY + 6 * s
            let reflRect = CGRect(x: x, y: reflTop, width: barW, height: reflH)
            let reflPath = Path(roundedRect: reflRect, cornerRadius: barW*0.22)
            context.fill(reflPath, with: .linearGradient(Gradient(colors: [theme.gradient[1].opacity(0.28), Color.clear]), startPoint: CGPoint(x:x, y:reflTop), endPoint: CGPoint(x:x, y:reflTop+reflH)))
        }

        if hat > 0.01 {
            var glow = context
            glow.blendMode = .plusLighter
            glow.fill(glints, with: .color(.white.opacity(min(1, 0.8 * hat))))
        }

        // ledge
        let ledgeRect = CGRect(x: gap/2, y: baseY + 4 * s, width: w - gap, height: 18 * s)
        let ledgePath = Path(roundedRect: ledgeRect, cornerRadius: 6 * s)
        let ledgeGrad = Gradient(colors: [Color(white:0.92), Color(white:0.68), Color(white:0.88), Color(white:0.62)])
        context.fill(ledgePath, with: .linearGradient(ledgeGrad, startPoint: CGPoint(x:0, y:ledgeRect.minY), endPoint: CGPoint(x:0, y:ledgeRect.maxY)))
        context.stroke(ledgePath, with: .color(.white.opacity(0.45)), lineWidth: 0.8 * s)
        for sx in [ledgeRect.minX + 10 * s, ledgeRect.maxX - 10 * s] {
            let screwRect = CGRect(x: sx - 4 * s, y: ledgeRect.midY - 4 * s, width: 8 * s, height: 8 * s)
            context.fill(Path(ellipseIn: screwRect), with: .radialGradient(Gradient(colors: [Color(white:0.75), Color(white:0.35)]), center: CGPoint(x:screwRect.midX, y:screwRect.midY), startRadius: 0, endRadius: 4 * s))
        }
        // scanlines
        let scanColor = Color.white.opacity(0.025)
        var scanPath = Path()
        var yy: CGFloat = visTop
        while yy < baseY {
            scanPath.move(to: CGPoint(x: gap, y: yy))
            scanPath.addLine(to: CGPoint(x: w - gap, y: yy))
            yy += 4 * s
        }
        context.stroke(scanPath, with: .color(scanColor), lineWidth: 0.7 * s)
    }

    /// Where a bar has fallen from, the space it left glows in the bar's
    /// colors and fades from the top down as the echoes age, with a faint
    /// ghost of its cap. Bars that held or rose leave nothing. Drawn behind
    /// the live bars.
    private func drawAfterglow(in context: GraphicsContext, echoes: [AfterglowEcho<BarHeights>], live: BarHeights, gradient: Gradient, gap: CGFloat, barW: CGFloat, maxBarH: CGFloat, baseY: CGFloat, scale s: CGFloat) {
        guard !echoes.isEmpty else { return }
        let liveHeights = (0..<barCount).map { live.height(of: $0, maxBarH: maxBarH, scale: s) }
        for echo in echoes {
            var glow = context
            glow.opacity = echo.fade
            var bodies = Path()
            var caps = Path()
            for i in 0..<barCount {
                let echoH = echo.frame.height(of: i, maxBarH: maxBarH, scale: s)
                let liveH = liveHeights[i]
                guard echoH > liveH + s else { continue }
                let x = gap + CGFloat(i) * (barW + gap)
                bodies.addRoundedRect(in: CGRect(x: x, y: baseY - echoH, width: barW, height: echoH - liveH), cornerSize: CGSize(width: barW * 0.32, height: barW * 0.32))
                caps.addRoundedRect(in: CGRect(x: x, y: baseY - echoH - 8 * s, width: barW, height: 4 * s), cornerSize: CGSize(width: 2 * s, height: 2 * s))
            }
            guard !bodies.isEmpty else { continue }
            let top = baseY - maxBarH
            glow.fill(bodies, with: .linearGradient(gradient, startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: baseY)))
            // Lifted toward the top so it reads as light, not a dull copy.
            glow.opacity = 0.18 * echo.fade
            glow.fill(bodies, with: .color(.white))
            glow.opacity = 0.5 * echo.fade
            glow.fill(caps, with: .color(.white))
        }
    }
}

/// One frame's bar heights for the afterglow trail: the inputs that set them,
/// so they can be redrawn at any stage size.
private struct BarHeights {
    var amplitudes: [CGFloat]
    var volume: CGFloat
    var sensitivity: Double
    var kick: Double

    init(spectrum: [CGFloat], count: Int, volume: CGFloat, sensitivity: Double, kick: Double) {
        amplitudes = (0..<count).map { i -> CGFloat in
            guard !spectrum.isEmpty else { return 0 }
            let specIdx = Int(Double(i) / Double(count) * Double(spectrum.count))
            return spectrum[min(specIdx, spectrum.count - 1)]
        }
        self.volume = volume
        self.sensitivity = sensitivity
        self.kick = kick
    }

    /// Bar `i`'s height on a stage whose tallest bar is `maxBarH`.
    func height(of i: Int, maxBarH: CGFloat, scale s: CGFloat) -> CGFloat {
        let amp = i < amplitudes.count ? amplitudes[i] : 0
        let targetH = (amp * maxBarH * CGFloat(sensitivity) * 0.95 + (volume * 14 + 6) * s) * CGFloat(1 + 0.12 * kick)
        return min(maxBarH, max(8 * s, targetH))
    }
}
