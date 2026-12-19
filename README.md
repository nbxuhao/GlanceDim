<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="GlanceDim Icon" />
</p>

<h1 align="center">GlanceDim</h1>

<p align="center">
  English | <a href="README_ZH.md">简体中文</a>
</p>

<p align="center">
  A minimal, native macOS menu bar utility built with Swift, SwiftUI, AVFoundation, Vision, IOKit, and ServiceManagement.<br />
  Keeps your display awake while you face it, dims it when you turn away, and lets you sleep instantly with hand gestures.
</p>

<p align="center">
  <img src="Resources/screenshot-menu.png" width="330" alt="GlanceDim Menu Bar Panel" />
</p>

## Features

- **Menu Bar Animated Ring Indicator** — Lives quietly in the menu bar (no Dock icon) with a pure animated ring and no distracting countdown digits:
  - **Green ring**: Facing the display; sleep prevented
  - **Amber depleting arc**: Facing away; counting down to sleep
  - **Amber filling arc with center dot**: Holding a sleep gesture
  - **Blue ring**: Smart Sleep Protection active (input, video/meeting/game assertion, or screen mirroring)
  - **Teal ring**: Gesture detection only
  - **Gray ring**: Paused, all detection off, locked, or display asleep
  - **Smooth recovery animation**: Turning back toward the screen smoothly closes and blends the amber arc back to green
- **Adaptive Light / Dark App Icon** — Minimalist porcelain & glacier-blue icon (`AppIcon.icon`) that automatically switches between Light and Dark appearances with macOS.
- **Native Liquid Glass UI** — Floating `24pt` continuous-corner Liquid Glass dropdown containing only live status and the two core toggles (**Face-Away Sleep** and **Gesture Sleep**). Uses native macOS 26 Liquid Glass APIs with automatic `.ultraThinMaterial` fallback on macOS 14–15.
- **Organized 4-Tab Settings Window** — Clean native Liquid Glass Settings panel (`Face-Away` / `Protection` / `Gestures` / `General`):
  - **Face-Away**: Orientation toggle, smooth continuous slider (`5–60s`, direct input up to `300s`), 3-level orientation sensitivity (**Relaxed / Balanced / Strict**), **Pre-Dim Before Sleep** toggle (**macOS Native** 25% capped at 30s, or **Custom** `1–60s`, smooth `0.85s` fade to 50%), and **Power Mode** (**Always / Battery Only**)
  - **Protection**: Smart Protection toggle, **Pause Camera When Protected** toggle, **Low-Light Protection** toggle, configurable **Input Idle Delay** (`0.5–5.0s`, direct input up to `30s`, default `1.0s`), and **App Whitelist** (choose apps or add running apps)
  - **Gestures**: Gesture toggle, 7 native Vision hand gestures, 3-level tightened gesture sensitivity (**Relaxed / Balanced / Strict**), hold duration (`0.5–3.0s`), and configurable **Wake Cooldown** (`0–15s`, direct input up to `60s`, default `5s`)
  - **General**: Instant hot-switching **Language** (System / English / 简体中文), native **Launch at Login** (`SMAppService.mainApp`), **Lock Screen on Sleep** toggle, **Camera selection** (Auto skips iPhone Continuity Camera by default), and Privacy shortcut to System Settings → Camera
- **7 Native Vision Hand Gestures** — Scale-invariant on-device hand-pose recognition with 2-frame start debounce, tightened thresholds, and configurable post-wake cooldown:
  - Open Palm ✋
  - Peace Sign ✌️
  - Fist ✊
  - Thumbs Up 👍
  - OK Sign 👌
  - Rock On 🤘
  - Shaka 🤙
- **Smart Sleep Protection & Low Power** — Automatically avoids accidental sleep while staying fully native and permission-free:
  - Shows a blue ring and optionally stops camera capture during keyboard/mouse activity, external display-sleep assertions (videos, meetings, presentations, games), or AirPlay/wired screen mirroring
  - Adaptive low-power timer (0Hz when paused/locked/asleep, 4Hz in steady state, 20Hz only during active countdowns)
  - Stops the camera and pauses detection on display sleep, system sleep (`willSleepNotification`), and screen lock, resuming automatically on wake/unlock

## Requirements

- macOS 14.0 or later (native Liquid Glass styling enabled automatically on macOS 26+)
- Xcode / Swift 6 toolchain

## Build & Run

```bash
chmod +x build_app.sh
./build_app.sh
open build/GlanceDim.app
```

> **Tip**: Move `GlanceDim.app` to `/Applications` before enabling **Launch at Login**.

On first launch, grant camera access when prompted. You can manage it anytime in **System Settings → Privacy & Security → Camera**.

## Privacy

All face-orientation and hand-gesture analysis runs 100% locally on-device using Apple's Vision framework. GlanceDim never records, saves, or uploads any camera frames or personal data.

## License

[MIT](LICENSE)
