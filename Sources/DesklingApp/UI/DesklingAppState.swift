import AppKit
import Combine
import DesklingCore
import Foundation
import ServiceManagement

/// Observable application state syncing persistent UserDefaults, live DesklingWorld, audio, and Launch at Login.
@MainActor
final class DesklingAppState: ObservableObject {
    private static let storageKey = "com.deskling.app.settings.v1"

    @Published var settings: DesklingSettings {
        didSet {
            persistSettings()
            applySettingsToEngine()
        }
    }

    @Published var accessibilityGranted: Bool = AccessibilityBoxScanner.isAccessibilityAuthorized
    @Published var sensedElementCount: Int = 0

    let world: DesklingWorld
    let soundSynth: SoundSynthesizer

    init() {
        let loaded = Self.loadSettings()
        self.settings = loaded
        self.world = DesklingWorld(
            worldBounds: Rect2D(x: 0, y: 0, width: 1440, height: 900),
            settings: loaded
        )
        self.soundSynth = SoundSynthesizer()
        self.soundSynth.isEnabled = loaded.soundEnabled
        self.soundSynth.volume = Float(loaded.soundVolume)

        self.world.onSoundCue = { [weak soundSynth] cue in
            Task { @MainActor in
                soundSynth?.play(cue)
            }
        }
    }

    func toggleSpeciesInRoster(_ species: CharacterSpecies) {
        var roster = settings.activeRoster
        if let idx = roster.firstIndex(of: species) {
            // Keep at least 1 buddy active
            if roster.count > 1 {
                roster.remove(at: idx)
            }
        } else if roster.count < 4 {
            roster.append(species)
        }
        settings.activeRoster = roster
    }

    func selectSingleSpecies(_ species: CharacterSpecies) {
        settings.activeRoster = [species]
    }

    func togglePause() {
        settings.isPaused.toggle()
    }

    func refreshAccessibilityStatus() {
        accessibilityGranted = AccessibilityBoxScanner.isAccessibilityAuthorized
    }

    func requestAccessibility() {
        AccessibilityBoxScanner.requestAccessibilityPermission()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.refreshAccessibilityStatus()
        }
    }

    func applyDockVisibility() {
        NSApp.setActivationPolicy(settings.showInDock ? .regular : .accessory)
    }

    private func applySettingsToEngine() {
        world.settings = settings
        world.syncRoster(to: settings.activeRoster)
        soundSynth.isEnabled = settings.soundEnabled
        soundSynth.volume = Float(settings.soundVolume)
        updateLaunchAtLogin(enabled: settings.launchAtLogin)
        applyDockVisibility()
    }

    private func updateLaunchAtLogin(enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                // Ignore in unsigned/dev builds where SMAppService requires bundled app
            }
        }
    }

    private func persistSettings() {
        if let encoded = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(encoded, forKey: Self.storageKey)
        }
    }

    private static func loadSettings() -> DesklingSettings {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(DesklingSettings.self, from: data) else {
            return .defaultSettings
        }
        return decoded
    }
}
