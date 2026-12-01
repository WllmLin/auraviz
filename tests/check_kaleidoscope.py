#!/usr/bin/env python3
"""Portable checks for the Kaleidoscope mode replacing Laser.

Run with: python3 tests/check_kaleidoscope.py
Needs only Python 3 — no Xcode, no macOS tools — so it runs anywhere.
It pins the shipped contract: the Laser view/mode is gone, the
Kaleidoscope view exists and is routed, build manifests list the new
file, and the view carries the rhythm/note sync hooks (beat-synced
rotation, bar-synced zoom, strobe-capped flash, drum accents, and
per-wedge spectrum energies with a loudest-band peak). It also pins
the smoothness contract: raw audio steps never reach the drawing —
smoothed energy drives the cruise speeds, petals ease and bloom into
their neighbours, the peak highlight melts via per-petal glows, drum
pulses are eased before they move anything, and ring radius/fade are
eased curves (ported below) with gentle ends.
"""
import pathlib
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


view_rel = "AuraViz/Visualizers/KaleidoscopeVisualizerView.swift"
old_rel = "AuraViz/Visualizers/LaserVisualizerView.swift"
view = read(view_rel)
theme = read("AuraViz/Theme.swift")
stage = read("AuraViz/Visualizers/VisualizerStage.swift")
commands = read("AuraViz/PerformanceCommands.swift")
pbx = read("AuraViz.xcodeproj/project.pbxproj")
build_sh = read("build.sh")
gen = read("generate_project.py")

check("kaleidoscope view file exists", bool(view))
check("laser view file removed", not (ROOT / old_rel).exists())
check("view struct defined", "struct KaleidoscopeVisualizerView" in view)
check("mode case renamed", 'case kaleidoscope = "Kaleidoscope"' in theme)
check("no .laser mode case left", "case laser" not in theme and ".laser" not in theme)
check("stage routes kaleidoscope", ".kaleidoscope" in stage and "KaleidoscopeVisualizerView(" in stage)
check("no LaserVisualizerView routing left", "LaserVisualizerView" not in stage)
check("shortcut sheet names Kaleidoscope", "Kaleidoscope" in commands and "/ Laser" not in commands)

for label, text in [("pbxproj", pbx), ("build.sh", build_sh), ("generate_project.py", gen)]:
    check(f"{label} lists new file", "KaleidoscopeVisualizerView.swift" in text)
    check(f"{label} drops old file", "LaserVisualizerView.swift" not in text)

# Mandala geometry: 8 mirrored petals, drifting rings, center flower.
check("eight sectors", "sectors = 8" in view)
check("drifting rings", "ringCount = 5" in view and "flightRadius" in view and "ringFade" in view)
check("old fly-out curve gone", "pow(progress, 1.35)" not in view)
check("curved petals", "wedgePath" in view and "addQuadCurve" in view)
check("center flower", "starPath" in view)
check("round strokes", "lineJoin: .round" in view and "lineCap: .round" in view)
check("stained-glass petal fill", "glow.fill(petal" in view)
check("additive glow", ".plusLighter" in view)
check("theme gradient palette kept", "ThemePalette" in view and "palette.sample" in view)

# Rhythm sync: rotation on the beat grid, zoom on the bar grid.
check("rotation beat-synced", "beatPhase(at:" in view and "BeatSyncedPhase" in view)
check("slow rotation (one turn per 48 beats)", "2 * Double.pi / 48" in view)
check("zoom bar-synced (one cycle per two bars)", "barPhase(at:" in view and "gridRate: 0.5" in view)
check("volume-only drift before tempo", "beat.bpm > 0" in view)
check("flash held to strobe cap", "strobeMinimumInterval" in view)

# Note sync: each petal owns a spectrum slice; loudest band peaks white.
check("per-wedge spectrum energies", "wedgeEnergies" in view and "spectrum.count" in view)
check("loudest-band peak wedge", "peakWedge" in view)

# Smoothness: nothing raw reaches the drawing.
check("smoothed energy drives cruise", "energyAttack" in view and "wallRate: 0.055 + 0.07 * energy" in view)
check("petals ease and bloom", "wedgeAttack" in view and "neighbourBloom" in view)
check("peak highlight melts", "peakGlows" in view and "peakGlowTime" in view)
check("beat glow eased", "flashLevel" in view and "flashAttack" in view)
check("drum pulses eased", "KaleidoscopeAccentSmoother" in view and "accentSmoother.advance" in view)
check("snare lean, not snap", "sector * 0.16" in view and "snare * sector / 2" not in view)
check("idle breath", "breathTime" in view)
check("afterglow at display-friendly cadence", "sampleInterval: 1.0 / 30" in view)

# Drum voices, scaled by beat reactivity like every other mode.
for voice in ["kick", "snare", "hat"]:
    check(f"{voice} accent wired", f"beat.{voice}.pulse" in view)
check("drum reactivity scaled", "drumReactivity.scaled(by: beatReactivity)" in view)

# Persistence: pre-rename stored "Laser" still lands on Kaleidoscope.
check("legacy mapping", 'case "Laser": self = .kaleidoscope' in theme)
check("settings use legacy mapping", "VisualMode.init(storedValue:)" in read("AuraViz/PerformanceState.swift"))
check("presets use legacy mapping", "VisualMode.init(storedValue:)" in read("AuraViz/Presets.swift"))

# Port of the ring curves and the followers; keep in step with the Swift.
def smootherstep(x):
    t = min(1.0, max(0.0, x))
    return t * t * t * (t * (t * 6 - 15) + 10)


def flight_radius(p):
    return 0.25 * p + 0.75 * (p * p * (3 - 2 * p))


def ring_fade(p):
    return smootherstep(p / 0.22) * (1 - smootherstep((p - 0.68) / 0.32))


def follow(value, target, dt, attack, release):
    import math
    tau = attack if target > value else release
    return value + (target - value) * (1 - math.exp(-dt / tau))


steps = [i / 200 for i in range(201)]
radii = [flight_radius(p) for p in steps]
check("radius starts at center, ends past corners", radii[0] == 0 and abs(radii[-1] - 1) < 1e-9)
check("radius monotonic", all(b >= a for a, b in zip(radii, radii[1:])))
speeds = [(b - a) * 200 for a, b in zip(radii, radii[1:])]
check("radius eases in (slow birth)", speeds[0] < 0.4)
check("radius eases out (soft exit)", speeds[-1] < 0.4)
check("radius cruises, never flies (peak speed < 1.6x mean)", max(speeds) < 1.6)
fades = [ring_fade(p) for p in steps]
check("fade born invisible, dies invisible", fades[0] == 0 and fades[-1] < 1e-9)
check("fade holds a plateau", ring_fade(0.45) > 0.99)
check("fade in is gradual (halfway by ~11%)", 0.4 < ring_fade(0.11) < 0.6)

# A raw step (drum hit / volume jump) must arrive as an ease, not a step:
# one 60 fps frame of the kick follower covers well under half the jump,
# and the tail is still settling a quarter second later.
v = follow(0.0, 1.0, 1 / 60, attack=0.045, release=0.32)
check("hit eased on first frame", 0.15 < v < 0.45)
v = 1.0
for _ in range(15):
    v = follow(v, 0.0, 1 / 60, attack=0.045, release=0.32)
check("hit sighs out (still settling at 250 ms)", 0.3 < v < 0.6)

# Truncation guard: balanced delimiters in the new view.
for open_c, close_c in [("{", "}"), ("(", ")"), ("[", "]")]:
    check(f"balanced {open_c}{close_c}", view.count(open_c) == view.count(close_c))
check("no placeholders", "TODO" not in view and "LaserLight" not in view)

print(f"\n{('ALL CHECKS PASSED' if not failures else 'FAILURES: ' + ', '.join(failures))}")
sys.exit(1 if failures else 0)
