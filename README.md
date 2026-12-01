# AuraViz — Aesthetic Audio Visualizer for macOS

Native macOS SwiftUI app with six aesthetic visualizer modes reacting to **volume** and **frequency**.

<img src="https://via.placeholder.com/900x480/0B0B12/FFFFFF?text=AuraViz+Preview" />

## Features

- **Six visualizers**
  - **Circle** — radial spectrum around a neon LED-tunnel core: BPM-synced tunnel rings, spectrum dot meter, segmented LED ring and a neon rim that flares with a shockwave on every kick
  - **Waves** — the chill mode: five translucent silk ribbons drifting like a slow tide at dusk (aurora curtains in a colder theme), bleeding off both sides of the stage under a soft haze and drifting dust. Each ribbon owns one broad overlapping slice of the spectrum (sub at the back, air at the front) followed over a third of a second to a second, so notes swell its crest and glow instead of spiking it; there is no grid, no centrepiece and no hard neon edge. Kicks and sustained bass become a slow tide lifting the deep front ribbons, snares a faint warmth through the middle ones, and hats only make the dust glint — every beat-driven brightness change is small and low-passed, so nothing flashes. At 0 beat reactivity the ribbons just breathe with the volume, and in silence they keep flowing at a calm minimum
  - **Bars** — 32 chrome/gel bars with glass highlight, mirrored reflection, grid, peak caps, chrome ledge & scanlines
  - **Tunnel** — hexagonal box-truss corridor after the bundled watermarked preview clip: layers of six wireframe boxes (inner and outer hexagons joined by radial struts and rails), each twisted a little further than the last so the corridor spirals toward a glowing core, built from steel tubes trimmed with neon strips and flying two layers per beat once a tempo is detected (volume sets the speed until then) while the corridor rolls one turn per 32 beats; rhythm drives the cool layer, which floods the whole stage in the theme's primary color on every beat — lighting the steel and turning the cool neon white-hot — and drops to black between (the clip's lit/dark strobe, held to the 3-per-second strobe cap) with a fully lit double hexagon launched down the corridor on every beat, and notes drive the warm layer, whose contrasting-color box outlines on the side walls (one color left, another right, as in the clip) burn with the pitch region they sit in (bass along the bottom of the screen, treble across the top) with the loudest band burning white-hot
  - **Beat** — the stage is just a background image you choose (Beat Background in the controls, the Performance menu, or drop an image on the preview while Beat is selected), filling the screen — **Keep Ratio** keeps the picture's proportions and crops whatever overhangs, **Stretch** stretches it to the screen's exact shape with nothing cropped (the **Fit** switch beside the image, or **Performance → Beat Background Fit**; remembered across launches); on every beat (held to the 3-per-second strobe cap) the image shakes with a sharp damped jolt, a slight twist and a zoom punch, and floods with the next of the theme's colors (keeping the picture's light and dark) before fading back to the original; sustained sub-bass — a drop — also holds a trembling push-in and keeps the color flooded for as long as the bass lasts, even between hits; under all of it the slow drift camera keeps the picture breathing; at 0 beat reactivity it takes no hits, only the drift and a faint volume tint, and without an image it shows a dark wash of the theme colors
  - **Kaleidoscope** — liquid kaleidoscope: five rings of eight curved, mirrored petals drift outward from a soft center flower (one slow zoom cycle per two bars once a tempo is detected, a lazy volume-driven cruise until then) while the mandala turns slowly (one turn per 48 beats) and breathes, drawn additively as glowing stained glass in the theme's gradient; every musical value is smoothed before it is drawn — each petal owns one slice of the spectrum and blooms into its neighbours so notes light a region around their pitch, the loudest band's glow melts from petal to petal, drum hits swell and sigh instead of snapping, and kick glows keep to the 3-per-second strobe cap

- **Lyrics overlay** — type lyrics, a track title or a shout-out into the **Lyrics** field under the sliders and toggle **Lyrics** (or press **L**) to lay it over any mode as big kinetic type, wrapped to fill the middle of the preview and output. Each character swells and thickens (regular → black weight) with the RMS volume on a wave that sweeps through the text (once per bar at full beat reactivity), every kick ripples out from the middle and punches the characters up, and the type runs along the theme's gradient with a kick-driven glow. Kick punches keep to the strobe cap; blackout and strobe cover it like the rest of the stage. Return, Esc or a click on the stage finishes editing; the single-key shortcuts are off while you type.

- **Image overlays** — lay logos, artwork or a sponsor slide over any mode, in the preview and the output. Click **Add Image…** in the **Images** row under the lyrics (or **Performance → Add Overlay Image…**), or drop image files on the preview; toggle **Images** (or press **I**) to fade them all in or out. Click an image's thumbnail to set its **placement** (center, a corner, or **Fill Stage** to cover the stage), **size**, **opacity**, **blend** (**Normal** keeps PNG transparency, **Screen** drops a black background so a logo on black floats over the visuals, **Add** adds the image's light for glowing artwork) and **beat pulse** (how far it punches up on each beat, scaled by Beat reactivity and kept to the strobe cap); right-click it to show / hide, bring to front, send to back or remove it. Images stack in thumbnail order under the lyrics; blackout, strobe and vibe kill cover them like the rest of the stage. Added files are copied to `~/Library/Application Support/com.auraviz.app/Overlays/`, so they stay put if the originals move, and are decoded at up to 3840 px on the long side (only the first frame of an animated GIF shows).

- **Drift camera** — a slow camera over the stage background (the theme orbs behind every mode, or Beat mode's picture) that makes it breathe: the zoom swells and settles between 2.5% and 7.5% in while the frame wanders, each on two slow sines with periods of about 20–70 seconds so the motion never visibly loops. The wander never exceeds the room the zoom makes, so a full-bleed Beat picture's edges never show, and it sits under Beat mode's shake and punch. It ignores the audio, advances only while audio runs (freezing in place when it stops), and frames the preview, the output and both sides of a transition the same way. The visualizers, lyrics and images over the background stay put.

- **Film grain** — a monochrome film finish over every mode, the lyrics and the images, in the preview and the output: gray grain that re-rolls 24 times a second like projected film (fine per-pixel noise mixed with softer clumps, overlay-blended so it rides the picture's midtones without tinting it), a faint grainy lift in the blacks, and a soft vignette. The **Film Grain** slider under Output Brightness sets the strength (0–100%, default 50%; 0% turns it off; remembered across launches). The strobe stays clean white over it; the dimmer and blackout take it down with the picture.

- **Afterglow** — whatever moves leaves a fading trail, in every mode, in the preview and the output, while anything holding still shows none: **Bars** glow in the space a falling bar just left, with a faint ghost of its cap; **Circle** bar tips leave streaks where they pulled back, following the ring's turn; **Waves** ribbon crests linger as they travel; **Kaleidoscope** petal outlines and note blooms streak as the rings drift out; **Tunnel**'s lit beat hexagons leave a trail of outlines as they fly past the viewer; **Beat** leaves ghost copies of the picture through every shake, punch and color flood. Each mode keeps a short history of its moving parts and redraws it fading out (quickly at first, like a phosphor), sampled more sparsely in the heavier modes. The **Afterglow** slider under Film Grain sets how long the trail lasts (0–100%, up to about half a second; default 50%; 0% turns it off; remembered across launches). Blackout, strobe and vibe kill cover it like the rest of the stage.

- **Audio input**
  - **System Audio mode** (default) — real-time audio from music, video, browsers, and other apps via `ScreenCaptureKit`. AuraViz excludes its own process audio and captures only a minimal 2×2 video stream to keep overhead low.
    - **Capture source** — click the status pill next to the input switch to capture only one app, such as your DJ software (rekordbox, Serato, Traktor, djay…), instead of all system audio, so notifications and other apps stay out of the visuals. The list comes from `ScreenCaptureKit`'s shareable content (regular apps, plus background apps that are playing); apps playing audio right now are listed first and marked **Playing** (macOS 14.2+). While the chosen app isn't running, AuraViz captures all system audio (the pill turns orange) and switches to the app when it launches, without restarting the stream; when it quits, capture falls back to system-wide. The HUD shows the captured app's name in place of SYSTEM AUDIO.
  - **Microphone mode** — optional live mic via `AVAudioEngine`.
  - Both live inputs use a 4096-point FFT via `Accelerate/vDSP`, a 64-band log-spaced spectrum, RMS volume, waveform samples, and dominant-frequency detection.

- **Drum detection** — besides the tempo-tracked beat, every hit is classified into three voices by where its energy lands: **kick** (40–150 Hz low thump), **snare** (250 Hz–5 kHz mid crack) and **hat** (6–16 kHz high sizzle). Each voice's detector tracks the rise in power across its FFT bins relative to the program level, so it works for quiet and loud sources and ignores the Sensitivity trim and auto gain. Snares and hats must also lift most of their bins at once, the way noise does, which sets them apart from sung or played notes. Leakage between neighbors (a kick's beater click in the snare band, a snare's wires in the hat band) is masked while the neighbor is hitting. Visualizers read `beat.kick` / `beat.snare` / `beat.hat` (hit count, last hit time, strength, activity envelope, `pulse(at:)`), alongside the unchanged beat API.
  - Each visualizer answers the drums its own way, on top of its beat effects: **Circle** kick shockwave, snare rim flare, hat LED twinkle · **Waves** kick tide swell, snare middle warmth, hat dust sparkle · **Bars** kick bounce, snare gloss (held to the strobe cap), hat cap glints · **Tunnel** kick corridor punch and core swell, snare-lit rails and roll jolt, hat corner sparks · **Beat** kick extra shake, snare brighter color flood, hat fine jitter · **Kaleidoscope** kick mandala swell, snare mirror lean, hat tip dust

- **Controls**
  - Auto Gain (on by default; **AGC** badge in the HUD) + Sensitivity (0.3–2.2×, a trim on top of Auto Gain while it is on) + Smoothing (0–92%) + Beat reactivity (0–100%, 0 = volume-only)
  - **Kick / Snare / Hat** reactivity (0–100% each) for the current visualizer, set separately for every mode and scaled by Beat reactivity; a dot beside each flashes on every detected hit
  - Every slider shows its value in a bubble over the knob while you hover or drag it; double-click a slider to reset it to its default
  - Theme: Aurora / Sunset / Ocean / Y2K Chrome / Stockholm / Tokyo Night / Cyberpunk / Chrome
  - Segmented mode switch, live volume & Hz HUD, play/pause
  - **Open Output** — opens the separate "AuraViz Output" window (visualizer only, on black) in native full screen on the display picked from its arrow menu; Esc in the output leaves full screen and the cursor hides over it after 2 s idle. Mode, theme and Circle FPS stay in sync with the control window's preview.
  - **Quit guard** — while the output window is open or audio capture is on, Quit (⌘Q, the app menu or the Dock) asks first. Return and Esc cancel, so the show keeps running; press ⌘Q again or click **Quit** to confirm. Closing the last window still quits without asking.
  - Mode, theme, Circle FPS, input, capture source, Auto Gain, Sensitivity, Smoothing, Beat reactivity, every mode's drum reactivity, the lyrics text and overlay toggle, and the overlay images with their settings and toggle are remembered across launches.

- **Presets** (header **Presets** button and the **Presets** menu)
  - Built-in: **Chill** (Waves, Ocean, high smoothing) · **Peak Time** (Circle, Cyberpunk, low smoothing, 60 FPS) · **Retro** (Bars, Y2K Chrome)
  - **Save Current…** stores mode, theme, Circle FPS, Sensitivity, Auto Gain, Smoothing, Beat reactivity and the mode's drum reactivity under a name (an existing name is replaced); **Delete** removes your own presets. Saved as JSON in `~/Library/Application Support/com.auraviz.app/Presets.json`.
  - Recalling a preset crossfades the preview and output to the new look over 0.5 s; the input source is left alone.

- **Performance shortcuts** (app-wide, so they work from either window; listed in the **Performance** menu and in the **?** cheat sheet, ⌘/)
  - **1 / 2 / 3 / 4 / 5 / 6** visual mode · **T / ⇧T** next / previous theme · **L** lyrics overlay on / off · **I** image overlays on / off
  - **Space** blackout: fades the preview and output to black over 300 ms while audio keeps running (a **BLACKOUT** badge shows in the HUD)
  - **K** vibe kill: for awkward silences or requests, fades the preview and output over 1 s to a neutral ambient loop — one dim grey orb slowly breathing on black, ignoring the audio. Any mode key (**1 – 6**), a mode pick or a preset recall brings the show back (an **AMBIENT** badge shows in the HUD; click it to exit too)
  - **S** (hold) white strobe over the stage, rate-limited to at most 3 flashes per second (photosensitivity limit), even when tapped quickly
  - **P** screenshot: saves the output's current frame (as shown, strobe and blackout included) to the Desktop as `AuraViz <date> at <time>.png`; a shutter flash and toast show in the control window only, never on the output. Needs Screen & System Audio Recording access.
  - **F** toggle the output window's full screen (opens it if closed) · **B** tap tempo · **[ / ]** nudge the tempo by ∓/± 0.5 BPM (**⇧[ / ⇧]** 0.1 BPM) without re-tapping; the beat grid keeps its phase, the HUD shows the adjusted tempo to a tenth with the offset (e.g. `128.5 BPM +0.5`), and detection keeps the offset until the track's tempo changes or you tap again · **R** reset sensitivity, smoothing, beat reactivity and every mode's drum reactivity · **H** show/hide controls

- **Aesthetic**
  - Dark mesh background with blurred aurora orbs, glassmorphism cards, rounded 22pt containers, ultraThinMaterial, neon gradients, glow + shadow.

## Project

```
AuraViz/
├── AuraViz.xcodeproj/project.pbxproj  # Xcode 14+ / macOS 14+ target
├── AuraViz/
│   ├── AuraVizApp.swift               # @main App, control WindowGroup + output Window
│   ├── ContentView.swift              # Header, preview card, controls
│   ├── PerformanceState.swift         # Shared mode / theme / FPS, blackout, rate-limited strobe, crossfade
│   ├── PerformanceCommands.swift      # Performance menu shortcuts + cheat-sheet overlay
│   ├── Presets.swift                  # Preset model, built-ins, JSON store, Presets menu; settings keys
│   ├── ImageOverlays.swift            # Overlay image model, store (copies, decoding), thumbnail chips + editor
│   ├── OutputWindow.swift             # Output window view, display placement, Esc, cursor hiding, screenshots
│   ├── Theme.swift                    # VisualMode, ColorTheme, glass modifiers
│   ├── AudioEngineManager.swift       # ScreenCaptureKit + AVAudioEngine + vDSP FFT
│   ├── BeatTracker.swift              # Kick onsets, spectral flux, BPM, beat phase, tap tempo; kick/snare/hat detection
│   ├── Visualizers/
│   │   ├── VisualizerStage.swift      # Mode switch → current visualizer; crossfading stage; scale factor
│   │   ├── CircularVisualizerView.swift
│   │   ├── WaveVisualizerView.swift
│   │   ├── Y2KBarVisualizerView.swift
│   │   ├── TunnelVisualizerView.swift
│   │   ├── BeatVisualizerView.swift
│   │   ├── KaleidoscopeVisualizerView.swift
│   │   ├── LyricsOverlayView.swift    # Kinetic-type lyrics laid over every mode
│   │   └── ImageOverlayView.swift     # Uploaded images laid over every mode, blended and beat-pulsed
│   ├── Assets.xcassets/AppIcon.appiconset
│   └── AuraViz.entitlements           # audio-input, no sandbox
└── build/AuraViz.app                  # pre-built (adhoc signed)
```

## Open in Xcode

```bash
open /Users/wlinwork/projects/AuraViz/AuraViz.xcodeproj
# Select scheme "AuraViz" → My Mac → Run (⌘R)
```

- On first launch Xcode may prompt to accept license / install components: accept.
- The entitlements file already grants `com.apple.security.device.audio-input`; if sandboxed, keep it.
- Deployment target macOS 14.0, Swift 5, no external dependencies.

## Build from CLI (without `xcodebuild` license fuss)

A helper script that mirrors what Xcode does, using the Xcode toolchain directly:

```bash
./build.sh
# produces build/AuraViz.app (arm64, adhoc signed)
```

`build.sh` compiles with:
```
swiftc -sdk $(xcrun --show-sdk-path) \
  -O -whole-module-optimization \
  -target arm64-apple-macosx14.0 \
  -load-plugin-library .../libSwiftUIMacros.dylib ...
```

## Audio details

- **System audio:** `ScreenCaptureKit` provides 48 kHz stereo PCM from apps playing through the Mac. The channels are mixed to mono for analysis, accumulated into overlapping 4096-sample windows, then transformed into waveform, level, frequency, and spectrum values.
- **Auto gain:** a peak-biased follower (≈0.15 s rise, ≈9 s fall) tracks the RMS level and the band energy and normalizes volume, waveform and spectrum against them (up to +30 dB boost / −18 dB cut), so quiet laptop sources and loud club feeds fill the same visual range. Below a −60 dBFS noise floor, or 40 dB under the tracked peak, the gain fades back to 0 dB and the reference holds, so silence and hiss stay dark and the next track starts at the previous level. With Auto Gain off the analysis is unchanged.
- **Analysis:** Hann window, real FFT, logarithmic 35 Hz–16 kHz bands, decibel compression, sensitivity, and fast-attack/exponential-release smoothing. System audio uses 50% overlap (about 23 updates/second at 48 kHz), while fixed ring/work buffers avoid allocations and array shifts in the hot path.

## Performance

- Circle can switch between 30 and 60 FPS, Waves animate at 30 FPS and Tunnel, Beat and Kaleidoscope at 60 FPS; all five stop scheduling frames when paused.
- Bars redraw only when new audio data arrives; there is no independent animation timer.
- Frequency-band boundaries are cached per sample rate, FFT storage is reused, and each analysis publishes one combined SwiftUI update.
- The standalone packaging script uses whole-module optimization for its production binary.

## Customization

- Add a theme in `Theme.swift` → `ColorTheme` enum.
- Tweak bar counts: `CircularVisualizerView` 72 bars, `Y2KBarVisualizerView` 32 bars.
- Adjust `barMax`, `sensitivity` scaling, or the Circle FPS toggle in `ContentView.swift`.

## Troubleshooting

- **System audio shows 0:** Play audio in another app. If prompted, allow AuraViz in System Settings → Privacy & Security → Screen & System Audio Recording, then press Start again (or relaunch if macOS asks you to).
- **Mic shows 0:** Click “Enable Microphone” and allow it in System Settings → Privacy & Security → Microphone → AuraViz.
- **`actool` / `xcodebuild -runFirstLaunch` fails:** Run Xcode.app once and accept the license via GUI; thereafter CLI builds work.

## License

MIT — do what you want with the gel.
