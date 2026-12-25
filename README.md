# Deskling ✨

**Tiny, screen-aware 2D desktop companions for macOS.**

Deskling brings adorable, ultra-lightweight little characters onto your live Mac desktop. Instead of staying stuck in a corner, they **sense your open windows, Dock, and UI buttons/boxes** — climbing ledges, leaping from high windows down to lower boxes with a mini-parachute, stopping for lunch with falling crumbs, sneaking to window edges for cheeky antics, reacting to the app you're using, and starting mini-journeys whenever you open something new!

---

## Features (v1.0 — 2D Edition)

- **5 Unique Selectable Characters (Multi-Buddy up to 4 at once!):**
  - ✨ **Bloop** *(Original Mascot)* — Glowing mochi-cloud sprite with a bobbing golden sprout.
  - 🐧 **Pebble** — Belly-sliding penguin in a cozy red scarf.
  - 🐱 **Mochi** — Ledge-climbing ginger cat with a swishing tail.
  - 🐦 **Pip** — Fluttering sky-blue bird that glides gently between high and low windows.
  - 🐭 **Nibbles** — Speedy little cheese-loving mouse.
- **True Screen & UI Awareness:**
  - Automatically walks on every visible macOS window (`CGWindowListCopyWindowInfo`) and the Dock.
  - Optional macOS Accessibility support (`AXUIElement`) lets Desklings discover and hop onto **buttons, search bars, and boxes** inside your active app.
- **Autonomous Mini-Journeys & Hilarious Creative Antics:**
  - Reacts immediately when you open a new window.
  - Ballistic jump physics to leap from taller boxes down to lower boxes (with automatic mini-parachute on high drops!).
  - Eating snacks/roti on ledges with falling crumbs.
  - **☕ Chai Break:** Sips steaming masala chai for a temporary speed boost!
  - **🪩 Disco / Bhangra Party:** Drops a shimmering overhead disco ball and dances — nearby buddies join in!
  - **🎣 Ledge Fishing:** Casts a tiny bamboo rod off a window edge and reels up a golden fish!
  - **🔍 Detective Mode:** Inspects buttons & boxes with a magnifying glass.
  - **🎨 Ledge Painter:** Puts on a red beret and paints colorful sparkles.
  - **💪 Mini Push-ups & 💫 Comic Trips:** Tiny ledge workouts with sweat drops and occasional funny stumbles.
  - Cheeky edge bathroom gag with privacy cloud *(toggleable in Preferences)*.
  - App-aware props: tiny glasses + laptop while coding, headphones while playing music, popcorn bucket while watching videos.
  - Interactive: hover gently to pet (❤️), click & drag to pick up and toss, right-click for instant actions.
- **Built-In Procedural Sound Synth (`AVAudioEngine`):**
  - Soft, non-intrusive footsteps, boing jumps, munches, chai sips, disco chirps, fish splashes, and more — toggle On/Off + volume slider anytime from the Menu Bar.
- **Zero Bloat, Native Swift:**
  - Pure Swift 5.9 + AppKit + CoreGraphics + SwiftUI + AVAudioEngine.
  - Zero third-party dependencies, < 5 MB universal binary, minimal battery/CPU usage.
  - Quick Pause/Hide shortcut (`⌘⇧D`) for meetings & screen sharing.

---

## Install or Build on macOS (macOS 13 Ventura or newer)

### Fastest Way: 1-Command Direct Install into `/Applications`
```bash
cd Deskling
chmod +x scripts/install.sh
./scripts/install.sh
```
That automatically compiles `Deskling.app`, copies it to `/Applications/Deskling.app`, and launches it right away!

### Option 1: One-Command Installable `.dmg` Build
```bash
chmod +x scripts/build-app.sh scripts/build-dmg.sh
./scripts/build-dmg.sh
```
Open `dist/Deskling-1.0.0.dmg` and drag **Deskling.app** into **Applications**!

For a **Universal Binary (Apple Silicon + Intel)** ready for release:
```bash
./scripts/build-dmg.sh --universal
```

### Option 2: Automated GitHub Releases (No Mac Required to Package!)
Push this repository to GitHub and either trigger the **Build & Release macOS DMG** workflow manually or push a version tag (`git tag v1.0.0 && git push --tags`). GitHub Actions (`macos-14`) automatically runs `swift test`, compiles the Universal `Deskling.app`, packages `Deskling-1.0.0.dmg`, and publishes it to GitHub Releases.

### Option 3: Developer ID Signing & Notarization (for Commercial Distribution)
Pass your Apple Developer ID certificate identity:
```bash
./scripts/build-app.sh --universal --sign="Developer ID Application: Your Name (TEAMID)"
./scripts/build-dmg.sh --universal
```
Then notarize with `xcrun notarytool submit dist/Deskling-1.0.0.dmg ...` and staple with `xcrun stapler staple dist/Deskling-1.0.0.dmg`.

---

## Architecture & Roadmap to v2.0 (3D Edition)

```
Sources/
├── DesklingCore/        # Pure Swift physics, ballistic jump solver, JourneyPlanner AI, multi-buddy world
│                        # + CharacterRendererProtocol boundary
└── DesklingApp/         # Native macOS WindowScanner, AccessibilityBoxScanner, Overlay NSPanel,
                         # Character2DRenderer, SoundSynthesizer, Menu Bar & Preferences UI
```

Because `DesklingCore` is completely decoupled behind `CharacterRendererProtocol`, **v2.0 (3D Edition)** will add a `SceneKit3DRenderer` sharing 100% of the existing physics, screen sensing, sound, and journey AI!

## License

MIT License — open-source friendly and ready for commercial or dual-licensed distribution.
