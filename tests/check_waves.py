#!/usr/bin/env python3
"""Portable checks for the vibey Waves mode (silk ribbons).

Run with: python3 tests/check_waves.py
Needs only Python 3 — no Xcode, no macOS tools — so it runs anywhere.
It pins the contract that makes Waves the chill mode instead of the old
oscilloscope look: no grid, no centrepiece, no white core and no mirrored
dome; five long, slow, translucent ribbons bleeding off both sides; broad
overlapping spectrum slices followed slowly (at least 0.15 s, up to over a
second) so notes swell instead of spiking; drums only as a small low-passed
tide, warmth and dust sparkle that can never flash; and the crest math
(ported below from WaveVisualizerView) staying smooth, low and slow even
in silence and at full energy.
"""
import math
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
failures = []


def check(label, ok):
    print(("PASS" if ok else "FAIL"), label)
    if not ok:
        failures.append(label)


def read(rel):
    p = ROOT / rel
    return p.read_text(errors="ignore") if p.exists() else ""


src = read("AuraViz/Visualizers/WaveVisualizerView.swift")
theme = read("AuraViz/Theme.swift")
readme = read("README.md")

# The unaesthetic old look is gone.
for gone in ("gridPath", "gridSpacing", "orbR", "orbGrad", "orbRect",
             "surgingBeatPhase", "WaveEchoFrame", "pushEchoFrame",
             "catmullRom", "distanceFromCenter"):
    check(f"old look removed: {gone}", gone not in src)
check("no white core stroke", ".white.opacity(0.55" not in src and "white core" not in src)
check("no centre shine line", "shine" not in src)
check("README old description gone", "with grid and central orb" not in readme)

# The new look is present and keeps the shared stage contract.
check("silk system defined", "private final class SilkSystem" in src)
check("silk frame defined", "private struct SilkFrame" in src)
check("uses theme palette (near-black stops skipped)", "ThemePalette(theme: theme)" in src)
check("additive soft glow", "blendMode = .plusLighter" in src)
check("afterglow parameter", re.search(r"var afterglow: Double = 0", src) is not None)
check("keeps a trail", re.search(r"@State private var trail = AfterglowTrail<\w+>", src) is not None)
check("records with the slider", "trail.update(" in src and "amount: afterglow" in src)
check("draws echoes by fade", "echo.fade" in src)
check("still 30 fps", "minimumInterval: 1.0 / 30.0" in src)
check("same public API", all(s in src for s in (
    "var spectrum: [CGFloat]", "var waveform: [CGFloat]", "var volume: CGFloat",
    "var theme: ColorTheme", "var sensitivity: Double", "var beatReactivity: Double = 0",
    "var drumReactivity = DrumReactivity.off")))
check("stage still feeds Waves", "WaveVisualizerView(spectrum: audio.spectrum, waveform: audio.waveform" in read("AuraViz/Visualizers/VisualizerStage.swift"))
check("README documents the chill mode", "the chill mode: five translucent silk ribbons" in readme)
check("braces balance", src.count("{") == src.count("}"))

# Ribbon table: five ribbons, back to front, long waves only.
ribbons = []
for m in re.finditer(
        r"Ribbon\(baseY: ([0-9.]+), thickness: ([0-9.]+), cycles: ([0-9.]+), "
        r"speed: ([0-9.]+), direction: (-?[0-9.]+), colorU: ([0-9.]+), alpha: ([0-9.]+)\)", src):
    ribbons.append(tuple(float(g) for g in m.groups()))
check(f"five ribbons parsed ({len(ribbons)})", len(ribbons) == 5)
BASE, THICK, CYCLES, SPEED, DIRECTION, COLORU, ALPHA = range(7)
check("base heights descend back to front",
      all(a[BASE] < b[BASE] for a, b in zip(ribbons, ribbons[1:])))
check("silk thickens toward the front",
      all(a[THICK] < b[THICK] for a, b in zip(ribbons, ribbons[1:])))
check("silk overlaps the next crest (no black holes in the water)",
      all(a[THICK] >= b[BASE] - a[BASE] for a, b in zip(ribbons, ribbons[1:])))
check("colour walks the gradient back to front",
      all(a[COLORU] < b[COLORU] for a, b in zip(ribbons, ribbons[1:]))
      and ribbons[0][COLORU] == 0 and ribbons[-1][COLORU] == 1)
check("fill deepens toward the front",
      all(a[ALPHA] < b[ALPHA] for a, b in zip(ribbons, ribbons[1:])) and ribbons[-1][ALPHA] <= 0.65)
check("only long wavelengths (1 to 2.5 across the stage)",
      all(1.0 <= r[CYCLES] <= 2.5 for r in ribbons))
check("neighbours counter-flow",
      all((a[DIRECTION] > 0) != (b[DIRECTION] > 0) for a, b in zip(ribbons, ribbons[1:])))
check("fill capped in code", "min(0.72, ribbon.alpha" in src)
check("motes capped in code", "min(0.30," in src)

# Broad overlapping spectrum slices cover the whole spectrum.
m = re.search(r"bandRanges: \[Range<Int>\] = \[(.*?)\]", src)
ranges = [(int(a), int(b)) for a, b in re.findall(r"(\d+)\.\.<(\d+)", m.group(1))] if m else []
check(f"five band ranges parsed ({ranges})", len(ranges) == 5)
check("bands cover 0..64", len(ranges) == 5 and ranges[0][0] == 0 and ranges[-1][1] == 64)
check("bands overlap", len(ranges) == 5 and all(nxt[0] < prev[1] for prev, nxt in zip(ranges, ranges[1:])))
check("bands are broad (at least 8 wide)", len(ranges) == 5 and all(b - a >= 8 for a, b in ranges))

# Followers and drift are slow. Constants are read out of the Swift.
def constant(name):
    m = re.search(rf"static let {name}(?:: TimeInterval)? = ([0-9.]+)", src)
    return float(m.group(1)) if m else float("nan")


TAUS = {n: constant(n) for n in (
    "bandAttack", "bandRelease", "volumeAttack", "volumeRelease",
    "tideAttack", "tideRelease", "warmthAttack", "warmthRelease",
    "sparkleAttack", "sparkleRelease")}
check(f"follower constants parsed ({TAUS})", all(v == v for v in TAUS.values()))
check("no follower faster than 0.15 s", all(v >= 0.15 for v in TAUS.values()))
check("releases take at least half a second",
      all(TAUS[n] >= 0.5 for n in TAUS if n.endswith("Release")))
check("bands and volume are the slowest",
      TAUS["bandAttack"] >= 0.3 and TAUS["volumeRelease"] >= 1.0)
WALL = constant("wallRate")
GRID = constant("gridRate")
check(f"drift rates parsed (wall {WALL}, grid {GRID})", WALL == WALL and GRID == GRID)
check("a crest takes over 15 s to travel (wall clock)", 2 * math.pi / WALL > 15)
check("tempo-synced drift still slow at 180 BPM", 2 * math.pi / (GRID * 3) > 10)
check("no surging beat phase", "surging" not in src.lower() or "no surge" in src)
check("drums scaled by beat reactivity", "drumReactivity.scaled(by: beatReactivity)" in src)
check("tide lift formula stays small", "0.004 + 0.003 * Double(idx)" in src)
check("crest amplitude formula stays low", "0.012 + 0.003 * Double(idx)" in src)

# Softer Waves drum defaults for new users.
dm = re.search(r"case \.waves: return DrumReactivity\(kick: ([0-9.]+), snare: ([0-9.]+), hat: ([0-9.]+)\)", theme)
defaults = tuple(float(g) for g in dm.groups()) if dm else ()
check(f"Waves drum defaults parsed ({defaults})", len(defaults) == 3)
check("Waves drum defaults softened", defaults and max(defaults) <= 0.65 and defaults[1] <= 0.45)


# Port of the crest and follower math; keep in step with the Swift.
def energy(bands, volume, idx):
    return min(1.0, max(0.0, bands[idx] * 0.85 + volume * 0.30))


def crest_y(u, t, bands, volume, tide, ribbon, idx, lag=0.0):
    e = energy(bands, volume, idx)
    phase = t * ribbon[SPEED] * ribbon[DIRECTION] - lag + idx * 1.7
    wave = (math.sin(2 * math.pi * ribbon[CYCLES] * u - phase)
            + 0.38 * math.sin(2 * math.pi * ribbon[CYCLES] * 2.3 * u + phase * 1.35 + 0.9)
            + 0.18 * math.sin(2 * math.pi * 0.65 * u + phase * 0.5))
    amplitude = 0.012 + 0.003 * idx + e * (0.016 + 0.005 * idx)
    return ribbon[BASE] - tide * (0.004 + 0.003 * idx) + (wave / 1.56) * amplitude


def follow(v, target, dt, attack, release):
    tau = attack if target > v else release
    return v + (target - v) * (1 - math.exp(-dt / tau))


US = [-0.04 + 1.08 * i / 200 for i in range(201)]

# Silence: calm but alive, and low.
for idx, ribbon in enumerate(ribbons):
    calm = [crest_y(u, 3.0, [0] * 5, 0.0, 0.0, ribbon, idx) for u in US]
    check(f"ribbon {idx}: silent swell under 4% of height",
          max(calm) - min(calm) < 0.04)
    later = [crest_y(u, 8.0, [0] * 5, 0.0, 0.0, ribbon, idx) for u in US]
    check(f"ribbon {idx}: still moving in silence",
          max(abs(a - b) for a, b in zip(calm, later)) > 0.005)

# Full energy: still low, smooth, inside the stage, not mirrored.
for idx, ribbon in enumerate(ribbons):
    loud = [crest_y(u, 5.0, [1] * 5, 1.0, 1.0, ribbon, idx) for u in US]
    check(f"ribbon {idx}: loud crest within 9% of its base",
          all(abs(y - ribbon[BASE]) < 0.09 for y in loud))
    check(f"ribbon {idx}: loud crest on stage", all(-0.02 < y < 1.02 for y in loud))
    steps = [abs(b - a) for a, b in zip(loud, loud[1:])]
    check(f"ribbon {idx}: no jagged steps", max(steps) < 0.01)
    inside = [crest_y(i / 100, 5.0, [1] * 5, 1.0, 0.0, ribbon, idx) for i in range(101)]
    mirrored = sum(abs(a - b) for a, b in zip(inside, reversed(inside))) / len(inside)
    check(f"ribbon {idx}: not a mirrored dome", mirrored > 0.002)
    hem = [crest_y(u, 5.0, [1] * 5, 1.0, 1.0, ribbon, idx, lag=0.7) + ribbon[THICK] for u in US]
    check(f"ribbon {idx}: hem hangs below the crest", all(h > c for h, c in zip(hem, loud)))

# Slow travel: one 30 fps frame barely moves a crest.
step = max(
    abs(crest_y(u, 5.0 + WALL / 30, [1] * 5, 1.0, 0.0, r, i)
        - crest_y(u, 5.0, [1] * 5, 1.0, 0.0, r, i))
    for i, r in enumerate(ribbons) for u in US)
check(f"one frame moves a crest by under 0.5% of height ({step:.5f})", step < 0.005)

# Tide: a gentle lift, biggest at the front, never a jolt.
lifts = [crest_y(0.5, 5.0, [0] * 5, 0.0, 0.0, r, i) - crest_y(0.5, 5.0, [0] * 5, 0.0, 1.0, r, i)
         for i, r in enumerate(ribbons)]
check("tide lifts every ribbon", all(l > 0 for l in lifts))
check("tide lifts the front most, by under 2% of height",
      lifts == sorted(lifts) and lifts[-1] <= 0.02)

# Follower step response: no jump on the way up, a long settle on the way down.
v = 0.0
for _ in range(3):  # 0.1 s at 30 fps
    v = follow(v, 1.0, 1 / 30, TAUS["bandAttack"], TAUS["bandRelease"])
check(f"band reaches only {v:.0%} in 0.1 s", v < 0.3)
for _ in range(27):  # 1.0 s total
    v = follow(v, 1.0, 1 / 30, TAUS["bandAttack"], TAUS["bandRelease"])
check(f"band settles by 1 s ({v:.0%})", v > 0.85)
for _ in range(30):  # 1 s of silence
    v = follow(v, 0.0, 1 / 30, TAUS["bandAttack"], TAUS["bandRelease"])
check(f"band still holds {v:.0%} after 1 s of silence", v > 0.25)

print()
if failures:
    print(f"{len(failures)} check(s) failed")
    sys.exit(1)
print("all waves checks passed")
