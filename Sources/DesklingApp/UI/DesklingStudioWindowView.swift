import DesklingCore
import SwiftUI

/// Full native macOS Deskling Studio control center window!
/// Opens cleanly when clicking the Dock icon, launching Deskling, or choosing "Open Studio" from the Menu Bar.
struct DesklingStudioWindowView: View {
    @ObservedObject var appState: DesklingAppState
    let onQuit: () -> Void

    @State private var selectedTab: StudioTab = .crew

    enum StudioTab: String, CaseIterable, Identifiable {
        case crew = "Crew & Look"
        case stories = "Stories & Play"
        case settings = "Settings"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top Studio Header Bar
            HStack(spacing: 14) {
                HStack(spacing: 10) {
                    Text("✨")
                        .font(.title)
                        .frame(width: 40, height: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(LinearGradient(colors: [.cyan, .blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                        )
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Deskling Studio v2.0")
                            .font(.title3.bold())
                        Text("\(appState.settings.activeRoster.count) of 6 active • \(appState.settings.renderDimension.rawValue) Mode • \(appState.settings.language.displayName)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                // Quick 2D / 3D Switcher
                Picker("", selection: $appState.settings.renderDimension) {
                    Text("2D Art").tag(RenderDimension.twoD)
                    Text("3D Toy").tag(RenderDimension.threeD)
                }
                .pickerStyle(.segmented)
                .frame(width: 140)

                // Quick English / Punjabi Switcher
                Picker("", selection: $appState.settings.language) {
                    Text("EN").tag(AppLanguage.english)
                    Text("ਪੰਜਾਬੀ").tag(AppLanguage.punjabi)
                }
                .pickerStyle(.segmented)
                .frame(width: 118)

                // Pause / Resume
                Button(action: { appState.togglePause() }) {
                    Label(
                        appState.settings.isPaused ? "Resume" : "Pause",
                        systemImage: appState.settings.isPaused ? "play.fill" : "pause.fill"
                    )
                }
                .buttonStyle(.borderedProminent)
                .tint(appState.settings.isPaused ? .green : .secondary)
                .controlSize(.regular)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(Color(nsColor: .windowBackgroundColor))

            Divider()

            // Clean Tab Strip
            Picker("", selection: $selectedTab) {
                ForEach(StudioTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)

            // Main Scrollable Content (Guarantees ZERO cutoff at any window size!)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch selectedTab {
                    case .crew:     crewSection
                    case .stories:  storiesSection
                    case .settings: settingsSection
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }

            Divider()

            // Status Footer
            HStack {
                if appState.accessibilityGranted {
                    Label("Sensing \(appState.sensedElementCount) boxes, icons, bars & text", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else {
                    Button(action: { appState.requestAccessibility() }) {
                        Label("Grant Accessibility for Icons, Buttons & Text", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .tint(.orange)
                    .controlSize(.small)
                }

                Spacer()

                Toggle("Show Sensed Boxes", isOn: $appState.settings.showSensedBoxesDebug)
                    .toggleStyle(.checkbox)
                    .font(.caption)

                Button("Quit Deskling", action: onQuit)
                    .buttonStyle(.link)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 8)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(minWidth: 680, idealWidth: 740, minHeight: 500, idealHeight: 570)
        .onAppear {
            appState.refreshAccessibilityStatus()
        }
    }

    // MARK: - Tab 1: All 9 Characters + Look Controls

    private var crewSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Choose Your Buddies (Pick up to 6 at once!)")
                    .font(.headline)
                Spacer()
                Button("Fun Pair") {
                    appState.settings.activeRoster = [.bloop, .mochi]
                }
                .controlSize(.small)
                Button("Party Squad (4)") {
                    appState.settings.activeRoster = [.bloop, .pebble, .koko, .zuzu]
                }
                .controlSize(.small)
            }

            // Spacious 3x3 Grid showing ALL 9 characters clearly!
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(CharacterSpecies.allCases) { species in
                    let isSelected = appState.settings.activeRoster.contains(species)
                    Button(action: { appState.toggleSpeciesInRoster(species) }) {
                        HStack(spacing: 10) {
                            Text(species.emoji)
                                .font(.system(size: 28))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(species.displayName)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.primary)
                                Text(appState.settings.language == .punjabi ? species.punjabiSubtitle : species.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle")
                                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.5))
                                .font(.title3)
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(isSelected ? Color.accentColor.opacity(0.14) : Color.secondary.opacity(0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Size, Energy & Audio Card
            GroupBox("Size, Energy & Audio") {
                VStack(spacing: 12) {
                    HStack {
                        Text("Character Size")
                            .frame(width: 110, alignment: .leading)
                        Slider(value: $appState.settings.characterSize, in: 34...74, step: 2)
                        Text("\(Int(appState.settings.characterSize)) px")
                            .font(.caption.monospacedDigit())
                            .frame(width: 44, alignment: .trailing)
                    }

                    HStack {
                        Text("Energy Level")
                            .frame(width: 110, alignment: .leading)
                        Picker("", selection: $appState.settings.energyMode) {
                            ForEach(EnergyMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    HStack {
                        Toggle("Sound Effects", isOn: $appState.settings.soundEnabled)
                            .frame(width: 140, alignment: .leading)
                        Slider(value: $appState.settings.soundVolume, in: 0.05...1.0)
                            .disabled(!appState.settings.soundEnabled)
                    }
                }
                .padding(8)
            }
        }
    }

    // MARK: - Tab 2: Live Mini-Stories & Creative Antics

    private var storiesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Trigger Live Desktop Stories")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                storyButton(
                    emoji: "🎯",
                    title: "Parachute Pop & Revenge!",
                    subtitle: "Shoots buddy's chute → plummet → wrestling match!",
                    tint: .red
                ) { appState.world.triggerStory(.parachutePopRevenge) }

                storyButton(
                    emoji: "🤼",
                    title: "Cute Wrestling & Body Slam",
                    subtitle: "Cartoon dust cloud, overhead lift & playful toss!",
                    tint: .orange
                ) { appState.world.triggerStory(.cuteWrestling) }

                storyButton(
                    emoji: "🏊",
                    title: "Swim Across Display",
                    subtitle: "Put on goggles & swim through screen with bubbles!",
                    tint: .cyan
                ) { appState.world.triggerStory(.aquariumSwim) }

                storyButton(
                    emoji: "🌀",
                    title: "Magic Portal Warp",
                    subtitle: "Dive into a glowing portal & pop out on another box!",
                    tint: .purple
                ) { appState.world.triggerStory(.portalWarp) }

                storyButton(
                    emoji: "💬",
                    title: "Buddy Conversation",
                    subtitle: "Cute back-and-forth chat in English or ਪੰਜਾਬੀ!",
                    tint: .blue
                ) { appState.world.triggerStory(.buddyConversation) }

                storyButton(
                    emoji: "🪩",
                    title: "Contagious Disco Party",
                    subtitle: "Drop disco balls & get everyone dancing together!",
                    tint: .pink
                ) { appState.world.partyAll() }
            }

            Text("Quick Antics")
                .font(.headline)
                .padding(.top, 4)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                Button("🎣 Deep Fishing") { appState.world.fishAll() }.buttonStyle(.bordered).frame(maxWidth: .infinity)
                Button("☕ Hot Chai")     { appState.world.chaiAll() }.buttonStyle(.bordered).frame(maxWidth: .infinity)
                Button("🍽️ Feed Snacks")  { appState.world.feedAll() }.buttonStyle(.bordered).frame(maxWidth: .infinity)
                Button("🦘 Hop Box")      { appState.world.jumpAll() }.buttonStyle(.bordered).frame(maxWidth: .infinity)
            }
        }
    }

    private func storyButton(emoji: String, title: String, subtitle: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(emoji).font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.bold()).foregroundStyle(.primary)
                    Text(subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 12).fill(tint.opacity(0.12)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(tint.opacity(0.45), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tab 3: Sensing, Language & App Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            GroupBox("Behaviors & Interactivity") {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Auto Mini-Stories (Wrestling, Parachute Pop, Swimming, Portals)", isOn: $appState.settings.storiesEnabled)
                    Toggle("React to Live Typing, Cursor Chasing & Window Dragging", isOn: $appState.settings.reactToCursorAndTyping)
                    Toggle("Show Cute Thought Bubbles", isOn: $appState.settings.showThoughtBubbles)
                    Toggle("App-Aware Moods (Coding, Music, Video)", isOn: $appState.settings.appReactionsEnabled)
                    Toggle("Sense All Windows, Boxes, Icons, Bars & Text", isOn: $appState.settings.buttonSensingEnabled)
                    Toggle("Cheeky Edge Bathroom Antics 🫣", isOn: $appState.settings.bathroomAnticsEnabled)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            GroupBox("macOS System") {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Show Deskling Icon in Dock (Recommended)", isOn: $appState.settings.showInDock)
                    Toggle("Launch Deskling at Login", isOn: $appState.settings.launchAtLogin)
                    HStack {
                        Text("Quick Pause / Hide Shortcut:")
                        Spacer()
                        Text("⌘ ⇧ D")
                            .font(.caption.monospaced().bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.secondary.opacity(0.15)))
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
