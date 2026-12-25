import DesklingCore
import SwiftUI

/// Native macOS Menu Bar popover for choosing characters, toggling sound, size, energy, and triggering fun actions.
struct MenuBarPopoverView: View {
    @ObservedObject var appState: DesklingAppState
    let onOpenPreferences: () -> Void
    let onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Deskling")
                        .font(.headline)
                    Text("2D Edition • \(appState.settings.activeRoster.count) active")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: { appState.togglePause() }) {
                    Label(
                        appState.settings.isPaused ? "Resume" : "Pause",
                        systemImage: appState.settings.isPaused ? "play.fill" : "pause.fill"
                    )
                    .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(appState.settings.isPaused ? .green : .secondary)
                .controlSize(.small)
            }

            Divider()

            // Character Picker (Click to toggle Multi-Buddy up to 4!)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Characters")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("Pick up to 4")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(CharacterSpecies.allCases) { species in
                        let isSelected = appState.settings.activeRoster.contains(species)
                        Button(action: { appState.toggleSpeciesInRoster(species) }) {
                            HStack(spacing: 8) {
                                Text(species.emoji)
                                    .font(.title3)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(species.displayName)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text(species.subtitle)
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.tint)
                                        .font(.caption)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(isSelected ? Color.accentColor.opacity(0.14) : Color.secondary.opacity(0.08))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(isSelected ? Color.accentColor.opacity(0.55) : Color.clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Quick Actions
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                Button(action: { appState.world.feedAll() }) {
                    Label("Feed", systemImage: "fork.knife")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(action: { appState.world.partyAll() }) {
                    Label("Party!", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(action: { appState.world.chaiAll() }) {
                    Label("Chai ☕", systemImage: "cup.and.saucer.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(action: { appState.world.jumpAll() }) {
                    Label("Jump!", systemImage: "arrow.up.forward.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Divider()

            // Sound Toggle & Volume
            VStack(alignment: .leading, spacing: 6) {
                Toggle(isOn: $appState.settings.soundEnabled) {
                    Label("Sound Effects", systemImage: appState.settings.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.subheadline)
                }
                .toggleStyle(.switch)
                .controlSize(.small)

                if appState.settings.soundEnabled {
                    HStack(spacing: 8) {
                        Image(systemName: "speaker.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Slider(value: $appState.settings.soundVolume, in: 0.05...1.0)
                            .controlSize(.small)
                        Image(systemName: "speaker.wave.3.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // Size & Energy
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Size")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Slider(value: $appState.settings.characterSize, in: 34...68, step: 2)
                        .controlSize(.small)
                    Text("\(Int(appState.settings.characterSize))px")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 34, alignment: .trailing)
                }

                Picker("Energy", selection: $appState.settings.energyMode) {
                    ForEach(EnergyMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .controlSize(.small)
            }

            // Live Sensing Status & Debug Outlines Toggle
            if appState.accessibilityGranted {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Sensing \(appState.sensedElementCount) icons, bars & letters")
                            .font(.caption.weight(.semibold))
                        Text("Drop a buddy on any icon, bar, or text!")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("Boxes", isOn: $appState.settings.showSensedBoxesDebug)
                        .toggleStyle(.checkbox)
                        .font(.caption2)
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.green.opacity(0.10)))
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles.rectangle.stack")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Enable Icon, Bar & Text Sensing")
                            .font(.caption.weight(.semibold))
                        Text("Grant Accessibility so buddies hop on icons & hang on text.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Allow") {
                        appState.requestAccessibility()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .controlSize(.mini)
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.12)))
            }

            Divider()

            // Footer
            HStack {
                Button("Preferences…", action: onOpenPreferences)
                    .buttonStyle(.link)
                    .font(.caption)
                Spacer()
                Button("Quit Deskling", action: onQuit)
                    .buttonStyle(.link)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(width: 310)
        .onAppear {
            appState.refreshAccessibilityStatus()
        }
    }
}
