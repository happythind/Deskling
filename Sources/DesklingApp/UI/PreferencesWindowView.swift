import DesklingCore
import SwiftUI

/// Native macOS Preferences window covering General, Behavior Antics, Permissions, and v2.0 3D Edition info.
struct PreferencesWindowView: View {
    @ObservedObject var appState: DesklingAppState

    var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            behaviorsTab
                .tabItem {
                    Label("Behaviors", systemImage: "figure.run")
                }

            permissionsTab
                .tabItem {
                    Label("Permissions", systemImage: "hand.raised")
                }

            aboutTab
                .tabItem {
                    Label("About", systemImage: "sparkles")
                }
        }
        .padding(16)
        .frame(width: 440, height: 340)
    }

    private var generalTab: some View {
        Form {
            Toggle("Launch Deskling at Login", isOn: $appState.settings.launchAtLogin)
            Toggle("Show Bloop Icon in Dock", isOn: $appState.settings.showInDock)
            Toggle("Enable Sound Effects", isOn: $appState.settings.soundEnabled)
            Slider(value: $appState.settings.soundVolume, in: 0.05...1.0) {
                Text("Sound Volume")
            }
            .disabled(!appState.settings.soundEnabled)

            Slider(value: $appState.settings.characterSize, in: 34...68, step: 2) {
                Text("Character Size (\(Int(appState.settings.characterSize)) pt)")
            }

            Picker("Energy Level", selection: $appState.settings.energyMode) {
                ForEach(EnergyMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            HStack {
                Text("Renderer")
                Spacer()
                Text("2D Vector (3D SceneKit coming in v2.0)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var behaviorsTab: some View {
        Form {
            Toggle("Show Cute Thought Bubbles", isOn: $appState.settings.showThoughtBubbles)
            Toggle("Cheeky Edge Bathroom Antics 🫣", isOn: $appState.settings.bathroomAnticsEnabled)
            Toggle("App-Aware Moods (Coding, Music, Video)", isOn: $appState.settings.appReactionsEnabled)
            Toggle("Sense Icons, Buttons, Bars & Letters", isOn: $appState.settings.buttonSensingEnabled)
            Toggle("Highlight Sensed Boxes (Visual Debug)", isOn: $appState.settings.showSensedBoxesDebug)

            Section {
                Text("Tip: Drag & drop a Deskling onto any Desktop icon, button, bar, or line of text — they snap right onto it! Hover to pet, or right-click for quick antics.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var permissionsTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: appState.accessibilityGranted ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                    .font(.largeTitle)
                    .foregroundStyle(appState.accessibilityGranted ? .green : .orange)
                VStack(alignment: .leading, spacing: 4) {
                    Text(appState.accessibilityGranted ? "Accessibility Connected" : "Accessibility Optional Permission")
                        .font(.headline)
                    Text("Window walking and jumping work automatically. Granting Accessibility lets Desklings also sense buttons, search bars, and boxes inside your active apps.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            HStack {
                Button("Open Accessibility Prompt") {
                    appState.requestAccessibility()
                }
                .buttonStyle(.borderedProminent)

                Button("Refresh Status") {
                    appState.refreshAccessibilityStatus()
                }
                .buttonStyle(.bordered)
            }

            Spacer()

            Text("Privacy: Deskling processes all window geometry 100% locally on your Mac. No screen pixels are recorded and no data leaves your device.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(8)
    }

    private var aboutTab: some View {
        VStack(spacing: 10) {
            Text("✨🐧🐱🐦🐭")
                .font(.largeTitle)
            Text("Deskling v1.2.0 (2D Edition)")
                .font(.title3.bold())
            Text("Tiny, screen-aware desktop companions for macOS.\nBuilt natively with Swift, AppKit, CoreGraphics & AVAudioEngine.")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Divider().padding(.vertical, 4)

            Text("Pause/Resume Shortcut: ⌘⇧D")
                .font(.caption.monospaced())
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.secondary.opacity(0.12)))

            Spacer()
        }
        .padding(12)
    }
}
