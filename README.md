# Deskling v2.0 ✨

**Screen-aware 2D & 3D desktop companions for macOS AND Windows — in English & ਪੰਜਾਬੀ (Punjabi)!**

Deskling brings adorable, ultra-lightweight desktop buddies onto your live macOS or Windows screen. They **sense every open window, button, search bar, Desktop icon, and line of text** — climbing ledges, hanging from letters, surfing bars on mini-skateboards, casting deep fishing lines off cliff edges, swimming across your display, diving through glowing magic portals, chatting with each other, and launching hilarious cartoon mini-stories!

---

## Launch Trailer 🎬

[![Deskling Launch Trailer](media/Deskling_YouTube_Thumbnail.png)](https://github.com/happythind/Deskling/releases/download/v2.0.0/Deskling_YouTube_Launch_Trailer.mp4)

- 🎥 **Watch / Download 1080p Launch Trailer (MP4):** [`Deskling_YouTube_Launch_Trailer.mp4`](https://github.com/happythind/Deskling/releases/download/v2.0.0/Deskling_YouTube_Launch_Trailer.mp4)
- 🖼️ **YouTube Thumbnail (1280×720 PNG):** [`Deskling_YouTube_Thumbnail.png`](https://github.com/happythind/Deskling/releases/download/v2.0.0/Deskling_YouTube_Thumbnail.png)

---

## What's New in v2.0.0

- **9 Unique Characters (Pick up to 6 active buddies at once!):**
  - ✨ **Bloop** *(Original Mochi-Sprite)*
  - 🐧 **Pebble** *(Belly-Slide Penguin)*
  - 🐱 **Mochi** *(Ledge-Climbing Ginger Cat)*
  - 🐦 **Pip** *(Flutter Songbird)*
  - 🐭 **Nibbles** *(Speedy Cheese Mouse)*
  - 🦊 **Koko** *(NEW — Ninja Red Panda)*
  - 🐉 **Zuzu** *(NEW — Spark Baby Dragon)*
  - 🐸 **Boba** *(NEW — Mega-Hop Froggy)*
  - 🤖 **Tiko** *(NEW — Retro Mini-Bot)*
- **Switchable 2D Art & 3D Toy Modes:**
  - **macOS:** Real hardware-accelerated **SceneKit 3D** collectible figurines with 3-point studio lighting + enhanced high-depth **2D** vector art.
  - **Windows:** Crisp **2D** vector mode + glossy radial-lit volumetric **3D Toy** mode.
- **Bilingual Thoughts & Conversations (English / ਪੰਜਾਬੀ):**
  - Switch between **English** and **Punjabi (ਪੰਜਾਬੀ)** anytime from Deskling Studio or the Menu Bar!
- **Interactive Multi-Buddy Mini-Stories & Live Display Reactivity:**
  - 🎯 **Parachute Pop & Revenge Fight:** One buddy parachutes down, another pops their chute with cartoon pellets → POP! → angry march → wrestling match!
  - 🤼 **Cute Wrestling & Body Slam:** Cartoon dust-cloud `POW!`/`BONK!` tumble, overhead lift, playful body slam, and laughs!
  - 🏊 **Aquarium Screen Swim:** Put on swim goggles and swim across the middle of your display leaving bubbles behind.
  - 🌀 **Magic Portal Warp:** Dive into a glowing portal and pop out on another window or box across your screen.
  - 💬 **Buddy Conversations:** Back-and-forth two-buddy chats in English or ਪੰਜਾਬੀ.
  - 🎣 **Deep Cliff-Edge Fishing:** Buddies detect real cliff drops and cast long visible lines deep down the screen with ripples and fish silhouettes.
  - ⚡ **Live Activity Reactions:** Reacts to fast typing, chasing your mouse cursor, dragging a window ("Whoa! Earthquake!"), and active apps (coding, music, video).
- **Full Native Deskling Studio App + Scrollable Menu Bar Popover:**
  - Opening Deskling from the Dock (macOS) or System Tray (Windows) opens the clean **Deskling Studio** window with a spacious 3×3 grid for all 9 characters, 2D/3D switch, English/ਪੰਜਾਬੀ switch, and one-click Story triggers.
  - Compact scrollable macOS Menu Bar popover ensures all 9 characters fit cleanly on every MacBook display.
- **Now Available for Both macOS AND Windows!**

---

## Download & Install

Grab the latest pre-built installers directly from [GitHub Releases](https://github.com/happythind/Deskling/releases/latest):

### macOS (macOS 13 Ventura or newer — Apple Silicon & Intel Universal)
- Download **`Deskling-v2.0.0-macOS.dmg`**, open it, and drag **Deskling.app** into **Applications**.
- Or run this 1-line auto-installer in Terminal:
  ```bash
  curl -L https://github.com/happythind/Deskling/releases/download/v2.0.0/Deskling-v2.0.0-macOS.dmg -o /tmp/Deskling.dmg && hdiutil attach /tmp/Deskling.dmg -nobrowse -quiet && rm -rf /Applications/Deskling.app && cp -R "/Volumes/Deskling v2.0.0/Deskling.app" /Applications/ && hdiutil detach "/Volumes/Deskling v2.0.0" -quiet && xattr -cr /Applications/Deskling.app && open /Applications/Deskling.app
  ```
- Enable **Accessibility** (`System Settings → Privacy & Security → Accessibility → Deskling`) so buddies can sense buttons, icons, bars, and text across your entire display.

### Windows (Windows 10 / 11 64-bit)
- Download **`Deskling-v2.0.0-Windows-x64.exe`** and double-click to run! Zero installation or extra runtime required (standalone self-contained `.NET 8` WPF app).

---

## Building from Source

### macOS
```bash
swift test
./scripts/build-dmg.sh --universal
```

### Windows
```powershell
dotnet publish Windows/DesklingWindows/DesklingWindows.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o dist-win
```

---

## Architecture

```text
Sources/
├── DesklingCore/        # Pure Swift physics, StoryDirector, JourneyPlanner, bilingual Localization, 9 species
└── DesklingApp/         # Native macOS WindowScanner, AccessibilityBoxScanner, Character2DRenderer,
                         # SceneKit3DOverlayView (3D), SoundSynthesizer, Deskling Studio & Menu Bar UI
Windows/
└── DesklingWindows/     # Native .NET 8 WPF Windows app (Win32 + UI Automation sensing, 2D/3D renderer,
                         # StoryDirector, procedural WAV audio synth, Deskling Studio & System Tray)
```

## License

MIT License — open-source friendly and ready for commercial or dual-licensed distribution.
