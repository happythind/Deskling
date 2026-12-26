import DesklingCore
import SwiftUI

/// Compact, guaranteed-to-fit macOS Menu Bar popover with internal ScrollView so ALL 9 characters
/// and controls are 100% accessible on any MacBook screen without ever overflowing!
struct MenuBarPopoverView: View {
    @ObservedObject var appState: DesklingAppState
    let onOpenStudio: () -> Void
    let onQuit: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Fixed Top Header (Always Visible!)
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Deskling v2.0")
                        .font(.headline)
                    Text("\(appState.settings.activeRoster.count) active • \(appState.settings.renderDimension.rawValue)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Open App", action: onOpenStudio)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                Button(action: { appState.togglePause() }) {
                    Image(systemName: appState.settings.isPaused ? "play.fill" : "pause.fill")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(appState.settings.isPaused ? "Resume" : "Pause")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            Divider()

            // Scrollable Body (Fits cleanly under Menu Bar on every screen height!)
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 10) {
                    // 2D/3D + English/Punjabi Quick Row
                    HStack(spacing: 6) {
                        Picker("", selection: $appState.settings.renderDimension) {
                            Text("2D").tag(RenderDimension.twoD)
                            Text("3D").tag(RenderDimension.threeD)
                        }
                        .pickerStyle(.segmented)
                        .controlSize(.small)

                        Picker("", selection: $appState.settings.language) {
                            Text("EN").tag(AppLanguage.english)
                            Text("ਪੰਜਾਬੀ").tag(AppLanguage.punjabi)
                        }
                        .pickerStyle(.segmented)
                        .controlSize(.small)
                    }

                    // Compact 3x3 Character Grid — ALL 9 characters fit cleanly!
                    HStack {
                        Text("Characters (up to 6)")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text("\(appState.settings.activeRoster.count)/6")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        ForEach(CharacterSpecies.allCases) { species in
                            let isSelected = appState.settings.activeRoster.contains(species)
                            Button(action: { appState.toggleSpeciesInRoster(species) }) {
                                VStack(spacing: 2) {
                                    Text(species.emoji)
                                        .font(.title3)
                                    Text(species.displayName)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.09))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.2)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Mini-Story Quick Launchers
                    Text("Stories & Fun")
                        .font(.caption.weight(.semibold))
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        Button("🎯 Pop Chute") { appState.world.triggerStory(.parachutePopRevenge) }
                            .buttonStyle(.bordered).controlSize(.small).frame(maxWidth: .infinity)
                        Button("🤼 Wrestle")   { appState.world.triggerStory(.cuteWrestling) }
                            .buttonStyle(.bordered).controlSize(.small).frame(maxWidth: .infinity)
                        Button("🏊 Swim")      { appState.world.swimAll() }
                            .buttonStyle(.bordered).controlSize(.small).frame(maxWidth: .infinity)
                        Button("🌀 Portal")    { appState.world.portalWarpAll() }
                            .buttonStyle(.bordered).controlSize(.small).frame(maxWidth: .infinity)
                        Button("🎣 Fish")      { appState.world.fishAll() }
                            .buttonStyle(.bordered).controlSize(.small).frame(maxWidth: .infinity)
                        Button("🪩 Disco")     { appState.world.partyAll() }
                            .buttonStyle(.bordered).controlSize(.small).frame(maxWidth: .infinity)
                    }

                    // Sound & Size Compact Controls
                    Toggle(isOn: $appState.settings.soundEnabled) {
                        Label("Sound", systemImage: appState.settings.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .font(.caption.weight(.medium))
                    }
                    .toggleStyle(.switch)
                    .controlSize(.mini)

                    HStack(spacing: 6) {
                        Text("Size").font(.caption2).foregroundStyle(.secondary)
                        Slider(value: $appState.settings.characterSize, in: 34...72, step: 2).controlSize(.small)
                        Text("\(Int(appState.settings.characterSize))").font(.caption2.monospacedDigit()).frame(width: 24)
                    }

                    // Sensing Status Badge
                    if appState.accessibilityGranted {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).font(.caption)
                            Text("Sensing \(appState.sensedElementCount) boxes & text").font(.caption2)
                            Spacer()
                            Toggle("Boxes", isOn: $appState.settings.showSensedBoxesDebug)
                                .toggleStyle(.checkbox).font(.caption2)
                        }
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.green.opacity(0.10)))
                    } else {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles.rectangle.stack").foregroundStyle(.orange).font(.caption)
                            Text("Enable Box & Text Sensing").font(.caption2.weight(.semibold))
                            Spacer()
                            Button("Allow") { appState.requestAccessibility() }
                                .buttonStyle(.borderedProminent).tint(.orange).controlSize(.mini)
                        }
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.orange.opacity(0.12)))
                    }
                }
                .padding(12)
            }
            .frame(maxHeight: 370)

            Divider()

            // Fixed Bottom Footer
            HStack {
                Button("Full Studio Window…", action: onOpenStudio)
                    .buttonStyle(.link)
                    .font(.caption)
                Spacer()
                Button("Quit", action: onQuit)
                    .buttonStyle(.link)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(width: 316)
        .onAppear {
            appState.refreshAccessibilityStatus()
        }
    }
}
