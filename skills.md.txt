# Skill: Modern Camera Coach UI (iOS SwiftUI)

## Goal
Build a sleek, high-contrast camera composition app inspired by modern photo-coach UIs without copying copyrighted assets or trademarks.

## Visual Direction
- **Full-bleed camera:** 100% edge-to-edge preview with zero thick borders or default gray toolbars.
- **Glassmorphism HUD:** Translucent dark pills (`ultraThinMaterial` + subtle `1px` white/15% hairline border) over bright sunsets so text stays readable.
- **Typography:** Rounded/SF Pro bold numerals for live score (`8.6`), compact Hebrew coaching pill (max 5-6 words), no clutter.
- **Color states:**
  - Neutral/Adjusting: warm amber/white accent
  - Ready/Aligned (`score >= 8`): emerald green glow + subtle haptic feedback
- **Directional guidance:** Animated, high-contrast arrow + subtle framing reticle in the center (toggleable), never blocking the subject.
- **Controls:** Large tactile shutter button at bottom-center, compact flash/zoom chips above it, discreet settings gear in top corner.
- **Animations:** Smooth spring transitions (`0.25s-0.35s`) when arrows or scores update; avoid jarring jumps.

## Anti-Patterns (Forbidden)
- Plain default `List`/`Form` look on the main camera screen
- Wall-of-text overlays or multiple stacked banners
- Hardcoded API keys or fake mock scores presented as live AI
