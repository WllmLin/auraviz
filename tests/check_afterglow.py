#!/usr/bin/env python3
"""Portable checks for the afterglow trail.

Run with: python3 tests/check_afterglow.py
Needs only Python 3 — no Xcode, no macOS tools — so it runs anywhere.
It pins the contract: a persisted Afterglow slider feeds every mode through
the shared stage, each mode keeps an AfterglowTrail of its moving parts and
draws the echoes from it, and the trail math (ported below from Afterglow /
AfterglowTrail) fades with age, scales with the slider, records at most one
echo per sample interval, never returns the live frame and leaves no trail
for parts holding still.
"""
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


V = "AuraViz/Visualizers/"
stage = read(V + "VisualizerStage.swift")
state = read("AuraViz/PerformanceState.swift")
presets = read("AuraViz/Presets.swift")
content = read("AuraViz/ContentView.swift")
readme = read("README.md")
modes = {
    "Circle": read(V + "CircularVisualizerView.swift"),
    "Waves": read(V + "WaveVisualizerView.swift"),
    "Bars": read(V + "Y2KBarVisualizerView.swift"),
    "Tunnel": read(V + "TunnelVisualizerView.swift"),
    "Beat": read(V + "BeatVisualizerView.swift"),
    "Kaleidoscope": read(V + "KaleidoscopeVisualizerView.swift"),
}

# Shared helper.
check("Afterglow constants defined", "enum Afterglow" in stage)
check("trail class defined", "final class AfterglowTrail<Frame>" in stage)
check("echo type defined", "struct AfterglowEcho<Frame>" in stage)

# Setting: persisted, clamped, with a slider, passed through the stage.
check("state property", "@Published var afterglow" in state)
check("persisted", "SettingsKey.afterglow" in state and 'static let afterglow = "afterglow"' in presets)
check("restored clamped", "SettingsKey.afterglow, in: Self.afterglowRange" in state)
check("slider in controls", "afterglowControl" in content and "$performance.afterglow" in content)
check("performance stage passes it", "afterglow: performance.afterglow)" in stage)
visualizer_stage = stage[stage.find("struct VisualizerStage"):stage.find("struct StageOrbs")]
check("every mode receives it", visualizer_stage.count("afterglow: afterglow") == 6)

# Each mode: takes the amount, keeps a trail, records into it, draws echoes.
for name, src in modes.items():
    check(f"{name}: afterglow parameter", re.search(r"var afterglow: Double = 0", src) is not None)
    check(f"{name}: keeps a trail", re.search(r"@State private var trail = AfterglowTrail<\w+>", src) is not None)
    check(f"{name}: records with the slider", "trail.update(" in src and "amount: afterglow" in src)
    check(f"{name}: draws echoes by fade", "echo.fade" in src)

# Bars keep ticking while the trail fades, even at 0 beat reactivity.
check("Bars timeline runs for the afterglow",
      "paused: !isActive || (beatReactivity <= 0 && afterglow <= 0)" in modes["Bars"])
# Echoes only where parts moved away (vacated space), so still parts don't glow.
check("Bars glow only where bars fell", "guard echoH > liveH + s" in modes["Bars"])
check("Circle streaks only where tips pulled back", "guard outer > liveOuter[i] + s" in modes["Circle"])
check("Tunnel skips rings that barely moved", "guard growth > 2 * s" in modes["Tunnel"])
# Beat: ghosts over the live picture, each with its own recorded pose.
beat = modes["Beat"]
check("Beat ghosts drawn over the live picture",
      -1 < beat.find("shot(live, size: size") < beat.find("shot(echo.frame, size: size"))
check("Beat ghosts keep their own camera", ".driftCamera(ghost.camera)" in beat)
check("README documents it", "**Afterglow**" in readme)


# Port of Afterglow / AfterglowTrail; keep in step with the Swift.
def constant(name):
    m = re.search(rf"static let {name}: TimeInterval = ([0-9.]+)(?: / ([0-9.]+))?", stage)
    if not m:
        return float("nan")
    return float(m.group(1)) / (float(m.group(2)) if m.group(2) else 1)


MAX_LEN = constant("maximumLength")
INTERVAL = constant("sampleInterval")
check(f"constants parsed (length {MAX_LEN}, interval {INTERVAL:.4f})", MAX_LEN == MAX_LEN and INTERVAL == INTERVAL)
check("trail is short (a quarter to half a second at full)", 0.25 <= MAX_LEN <= 0.6)


def length(amount):
    return MAX_LEN * min(1, max(0, amount))


def fade(age, ln):
    if ln <= 0 or age < 0 or age >= ln:
        return 0.0
    r = 1 - age / ln
    return r * r


class Trail:
    def __init__(self, interval=INTERVAL):
        self.interval = interval
        self.samples = []

    def update(self, frame, now, amount, active=True):
        ln = length(amount)
        if ln <= 0:
            self.samples = []
            return []
        if self.samples and now < self.samples[-1][0]:
            self.samples = []
        if active and (not self.samples or now - self.samples[-1][0] >= self.interval):
            self.samples.append((now, frame))
        self.samples = [s for s in self.samples if now - s[0] < ln]
        out = []
        for t, f in self.samples:
            fd = fade(now - t, ln)
            if now > t and fd > 0.01:
                out.append((f, fd))
        return out


# Fade: full when fresh, monotonic, gone by the end.
ln = length(1)
ages = [i * ln / 100 for i in range(101)]
fades = [fade(a, ln) for a in ages]
check("fade starts at 1", abs(fades[0] - 1) < 1e-9)
check("fade falls monotonically", all(b <= a for a, b in zip(fades, fades[1:])))
check("fade gone at the end", fades[-1] == 0)

# Off at 0: nothing kept.
t = Trail()
for i in range(60):
    echoes = t.update(i, i / 60, 0)
check("no echoes at 0%", echoes == [] and t.samples == [])

# Steady 60 fps run at full: echoes oldest first, live frame excluded, bounded count.
t = Trail()
for i in range(240):
    now = i / 60
    echoes = t.update(i, now, 1)
check("live frame never returned", all(f != 239 for f, _ in echoes))
check("echoes oldest first, fresher brighter",
      [f for f, _ in echoes] == sorted(f for f, _ in echoes) and
      all(a[1] <= b[1] for a, b in zip(echoes, echoes[1:])))
expected = int(MAX_LEN / INTERVAL) + 1
check(f"echo count bounded ({len(echoes)} ≤ {expected})", 0 < len(echoes) <= expected)

# Several updates per frame (preview, output, both transition layers) record once.
t = Trail()
for i in range(120):
    for _ in range(4):
        t.update(i, i / 60, 1)
gaps = [b[0] - a[0] for a, b in zip(t.samples, t.samples[1:])]
check("one sample per interval despite repeated updates", all(g >= INTERVAL - 1e-9 for g in gaps))

# Longer at higher amounts.
def last_echo_age(amount):
    tr = Trail()
    out = []
    for i in range(240):
        out = tr.update(i, i / 60, amount)
    return (239 - min(f for f, _ in out)) / 60 if out else 0


check("higher amount, longer trail", last_echo_age(0.25) < last_echo_age(0.5) < last_echo_age(1.0))

# Clock rewind (new session) drops the old trail.
t = Trail()
for i in range(30):
    t.update(i, 10 + i / 60, 1)
check("rewind clears trail", t.update("new", 0.0, 1) == [])

# Paused (inactive): nothing new recorded; the old trail ages out.
t = Trail()
for i in range(30):
    t.update(i, i / 60, 1)
before = len(t.samples)
t.update("paused", 0.5 + 1 / 60, 1, active=False)
check("inactive records nothing", all(f != "paused" for _, f in t.samples) and len(t.samples) <= before)

# Bars: a bar holding its height leaves no glow; a falling bar glows above it.
def vacated(echo_h, live_h, s=1.0):
    return echo_h > live_h + s


check("still bar leaves nothing", not vacated(120, 120))
check("rising bar leaves nothing", not vacated(80, 120))
check("falling bar glows", vacated(180, 120))

print()
if failures:
    print(f"{len(failures)} check(s) failed")
    sys.exit(1)
print("all afterglow checks passed")
