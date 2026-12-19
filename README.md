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
  - **Teal ring**: Gesture detection only
  - **Gray ring**: Paused, all detection off, or display asleep
  - **Smooth recovery animation**: Turning back toward the screen smoothly closes and blends the amber arc back to green
- **Native Liquid Glass UI** — Floating `24pt` continuous-corner Liquid Glass dropdown containing only live status and the two core toggles (**Face-Away Sleep** and **Gesture Sleep**). Uses native macOS 26 Liquid Glass APIs with automatic `.ultraThinMaterial` fallback on macOS 14–15.
- **Dedicated Settings Window** — Clean native Liquid Glass Settings panel for:
  - **Language**: System / English / 简体中文 (instant hot-switching)
  - **Launch at Login**: Native `SMAppService.mainApp` integration
  - **Face-Away Sleep**: Enable toggle, smooth continuous slider (`5–60s`, direct input up to `300s`), and 3-level orientation sensitivity (**Relaxed / Balanced / Strict**)
  - **Gesture Sleep**: Enable toggle, 7 native Vision hand gestures, hold duration (`0.5–3.0s`), and 3-level gesture sensitivity (**Relaxed / Balanced / Strict**)
  - **Privacy & Permissions**: Quick shortcut to System Settings → Camera
- **7 Native Vision Hand Gestures** — Scale-invariant on-device hand-pose recognition with single-frame debounce and a 5-second post-sleep cooldown:
  - Open Palm ✋
  - Peace Sign ✌️
  - Fist ✊
  - Thumbs Up 👍
  - OK Sign 👌
  - Rock On 🤘
  - Shaka 🤙
- **Smart Sleep Protection** — Automatically avoids accidental sleep while staying fully native and permission-free:
  - Resets the face-away countdown on keyboard, mouse, or trackpad activity
  - Pauses face-away sleep when other apps hold display-sleep assertions (videos, meetings, presentations, games)
  - Pauses face-away sleep during AirPlay or wired screen mirroring
  - Stops the camera and pauses detection when macOS is locked (resumes on unlock)
- **Automatic Sleep/Wake Handling** — Stops the camera and releases wake assertions whenever the display sleeps, and automatically resumes on wake.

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
