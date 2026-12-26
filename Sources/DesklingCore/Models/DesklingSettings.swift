import Foundation

/// How active and adventurous Desklings behave.
public enum EnergyMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case chill
    case playful
    case chaotic

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .chill:   return "Chill"
        case .playful: return "Playful"
        case .chaotic: return "Chaotic"
        }
    }

    public var decisionIntervalRange: ClosedRange<Double> {
        switch self {
        case .chill:   return 5.5...10.0
        case .playful: return 2.8...6.0
        case .chaotic: return 1.4...3.2
        }
    }

    public var jumpProbability: Double {
        switch self {
        case .chill:   return 0.24
        case .playful: return 0.48
        case .chaotic: return 0.68
        }
    }
}

/// Visual rendering backend: crisp enhanced 2D OR real-time SceneKit 3D figurines!
public enum RenderDimension: String, CaseIterable, Codable, Identifiable, Sendable {
    case twoD = "2D"
    case threeD = "3D"

    public var id: String { rawValue }
}

/// Persistent user configuration for Deskling v2.0.
public struct DesklingSettings: Codable, Equatable, Sendable {
    public var activeRoster: [CharacterSpecies]
    public var characterSize: Double          // Logical character height in points (34...76)
    public var soundEnabled: Bool
    public var soundVolume: Double            // 0.0...1.0
    public var energyMode: EnergyMode
    public var language: AppLanguage          // English or Punjabi (ਪੰਜਾਬੀ)!
    public var bathroomAnticsEnabled: Bool
    public var buttonSensingEnabled: Bool
    public var appReactionsEnabled: Bool
    public var storiesEnabled: Bool           // Wrestling, parachute-pop revenge, swimming, portals, conversations
    public var reactToCursorAndTyping: Bool
    public var showThoughtBubbles: Bool
    public var showSensedBoxesDebug: Bool
    public var showInDock: Bool
    public var isPaused: Bool
    public var launchAtLogin: Bool
    public var renderDimension: RenderDimension

    public static let defaultSettings = DesklingSettings(
        activeRoster: [.bloop, .mochi],
        characterSize: 50,
        soundEnabled: true,
        soundVolume: 0.45,
        energyMode: .playful,
        language: .english,
        bathroomAnticsEnabled: true,
        buttonSensingEnabled: true,
        appReactionsEnabled: true,
        storiesEnabled: true,
        reactToCursorAndTyping: true,
        showThoughtBubbles: true,
        showSensedBoxesDebug: false,
        showInDock: true,
        isPaused: false,
        launchAtLogin: false,
        renderDimension: .twoD
    )

    public init(
        activeRoster: [CharacterSpecies],
        characterSize: Double,
        soundEnabled: Bool,
        soundVolume: Double,
        energyMode: EnergyMode,
        language: AppLanguage = .english,
        bathroomAnticsEnabled: Bool,
        buttonSensingEnabled: Bool,
        appReactionsEnabled: Bool,
        storiesEnabled: Bool = true,
        reactToCursorAndTyping: Bool = true,
        showThoughtBubbles: Bool,
        showSensedBoxesDebug: Bool = false,
        showInDock: Bool = true,
        isPaused: Bool,
        launchAtLogin: Bool,
        renderDimension: RenderDimension
    ) {
        self.activeRoster = activeRoster.isEmpty ? [.bloop] : Array(activeRoster.prefix(6))
        self.characterSize = min(max(characterSize, 32), 76)
        self.soundEnabled = soundEnabled
        self.soundVolume = min(max(soundVolume, 0), 1)
        self.energyMode = energyMode
        self.language = language
        self.bathroomAnticsEnabled = bathroomAnticsEnabled
        self.buttonSensingEnabled = buttonSensingEnabled
        self.appReactionsEnabled = appReactionsEnabled
        self.storiesEnabled = storiesEnabled
        self.reactToCursorAndTyping = reactToCursorAndTyping
        self.showThoughtBubbles = showThoughtBubbles
        self.showSensedBoxesDebug = showSensedBoxesDebug
        self.showInDock = showInDock
        self.isPaused = isPaused
        self.launchAtLogin = launchAtLogin
        self.renderDimension = renderDimension
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Self.defaultSettings
        self.activeRoster = (try? c.decode([CharacterSpecies].self, forKey: .activeRoster)) ?? d.activeRoster
        self.characterSize = (try? c.decode(Double.self, forKey: .characterSize)) ?? d.characterSize
        self.soundEnabled = (try? c.decode(Bool.self, forKey: .soundEnabled)) ?? d.soundEnabled
        self.soundVolume = (try? c.decode(Double.self, forKey: .soundVolume)) ?? d.soundVolume
        self.energyMode = (try? c.decode(EnergyMode.self, forKey: .energyMode)) ?? d.energyMode
        self.language = (try? c.decode(AppLanguage.self, forKey: .language)) ?? d.language
        self.bathroomAnticsEnabled = (try? c.decode(Bool.self, forKey: .bathroomAnticsEnabled)) ?? d.bathroomAnticsEnabled
        self.buttonSensingEnabled = (try? c.decode(Bool.self, forKey: .buttonSensingEnabled)) ?? d.buttonSensingEnabled
        self.appReactionsEnabled = (try? c.decode(Bool.self, forKey: .appReactionsEnabled)) ?? d.appReactionsEnabled
        self.storiesEnabled = (try? c.decode(Bool.self, forKey: .storiesEnabled)) ?? true
        self.reactToCursorAndTyping = (try? c.decode(Bool.self, forKey: .reactToCursorAndTyping)) ?? true
        self.showThoughtBubbles = (try? c.decode(Bool.self, forKey: .showThoughtBubbles)) ?? d.showThoughtBubbles
        self.showSensedBoxesDebug = (try? c.decode(Bool.self, forKey: .showSensedBoxesDebug)) ?? false
        self.showInDock = (try? c.decode(Bool.self, forKey: .showInDock)) ?? true
        self.isPaused = (try? c.decode(Bool.self, forKey: .isPaused)) ?? false
        self.launchAtLogin = (try? c.decode(Bool.self, forKey: .launchAtLogin)) ?? false
        self.renderDimension = (try? c.decode(RenderDimension.self, forKey: .renderDimension)) ?? .twoD
    }
}
