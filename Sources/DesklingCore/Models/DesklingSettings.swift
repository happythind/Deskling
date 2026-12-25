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
        case .playful: return 0.44
        case .chaotic: return 0.64
        }
    }
}

/// Visual rendering backend. v1.x ships crisp 2D; v2.0 adds SceneKit 3D sharing the same engine.
public enum RenderDimension: String, CaseIterable, Codable, Sendable {
    case twoD = "2D"
    case threeD = "3D"
}

/// Persistent user configuration for Deskling.
public struct DesklingSettings: Codable, Equatable, Sendable {
    public var activeRoster: [CharacterSpecies]
    public var characterSize: Double          // Logical character height in points (34...72)
    public var soundEnabled: Bool
    public var soundVolume: Double            // 0.0...1.0
    public var energyMode: EnergyMode
    public var bathroomAnticsEnabled: Bool
    public var buttonSensingEnabled: Bool
    public var appReactionsEnabled: Bool
    public var showThoughtBubbles: Bool
    public var showSensedBoxesDebug: Bool
    public var showInDock: Bool
    public var isPaused: Bool
    public var launchAtLogin: Bool
    public var renderDimension: RenderDimension

    public static let defaultSettings = DesklingSettings(
        activeRoster: [.bloop],
        characterSize: 48,
        soundEnabled: true,
        soundVolume: 0.45,
        energyMode: .playful,
        bathroomAnticsEnabled: true,
        buttonSensingEnabled: true,
        appReactionsEnabled: true,
        showThoughtBubbles: true,
        showSensedBoxesDebug: false,
        showInDock: false,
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
        bathroomAnticsEnabled: Bool,
        buttonSensingEnabled: Bool,
        appReactionsEnabled: Bool,
        showThoughtBubbles: Bool,
        showSensedBoxesDebug: Bool = false,
        showInDock: Bool = false,
        isPaused: Bool,
        launchAtLogin: Bool,
        renderDimension: RenderDimension
    ) {
        self.activeRoster = activeRoster.isEmpty ? [.bloop] : Array(activeRoster.prefix(4))
        self.characterSize = min(max(characterSize, 32), 76)
        self.soundEnabled = soundEnabled
        self.soundVolume = min(max(soundVolume, 0), 1)
        self.energyMode = energyMode
        self.bathroomAnticsEnabled = bathroomAnticsEnabled
        self.buttonSensingEnabled = buttonSensingEnabled
        self.appReactionsEnabled = appReactionsEnabled
        self.showThoughtBubbles = showThoughtBubbles
        self.showSensedBoxesDebug = showSensedBoxesDebug
        self.showInDock = showInDock
        self.isPaused = isPaused
        self.launchAtLogin = launchAtLogin
        self.renderDimension = renderDimension
    }

    // Backwards-compatible decoding so existing v1.0/v1.1 UserDefaults load cleanly!
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Self.defaultSettings
        self.activeRoster = (try? c.decode([CharacterSpecies].self, forKey: .activeRoster)) ?? d.activeRoster
        self.characterSize = (try? c.decode(Double.self, forKey: .characterSize)) ?? d.characterSize
        self.soundEnabled = (try? c.decode(Bool.self, forKey: .soundEnabled)) ?? d.soundEnabled
        self.soundVolume = (try? c.decode(Double.self, forKey: .soundVolume)) ?? d.soundVolume
        self.energyMode = (try? c.decode(EnergyMode.self, forKey: .energyMode)) ?? d.energyMode
        self.bathroomAnticsEnabled = (try? c.decode(Bool.self, forKey: .bathroomAnticsEnabled)) ?? d.bathroomAnticsEnabled
        self.buttonSensingEnabled = (try? c.decode(Bool.self, forKey: .buttonSensingEnabled)) ?? d.buttonSensingEnabled
        self.appReactionsEnabled = (try? c.decode(Bool.self, forKey: .appReactionsEnabled)) ?? d.appReactionsEnabled
        self.showThoughtBubbles = (try? c.decode(Bool.self, forKey: .showThoughtBubbles)) ?? d.showThoughtBubbles
        self.showSensedBoxesDebug = (try? c.decode(Bool.self, forKey: .showSensedBoxesDebug)) ?? false
        self.showInDock = (try? c.decode(Bool.self, forKey: .showInDock)) ?? false
        self.isPaused = (try? c.decode(Bool.self, forKey: .isPaused)) ?? false
        self.launchAtLogin = (try? c.decode(Bool.self, forKey: .launchAtLogin)) ?? false
        self.renderDimension = (try? c.decode(RenderDimension.self, forKey: .renderDimension)) ?? .twoD
    }
}
