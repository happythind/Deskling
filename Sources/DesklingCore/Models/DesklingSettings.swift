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
        case .chill:   return 0.16
        case .playful: return 0.34
        case .chaotic: return 0.52
        }
    }
}

/// Visual rendering backend. v1.0 ships crisp 2D; v2.0 adds SceneKit 3D sharing the same engine.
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
        self.isPaused = isPaused
        self.launchAtLogin = launchAtLogin
        self.renderDimension = renderDimension
    }
}
