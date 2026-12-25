import Foundation

/// Playable desktop companion species.
/// Each species has distinct movement traits, favorite foods, and visual accessories.
public enum CharacterSpecies: String, CaseIterable, Codable, Identifiable, Sendable {
    case bloop   // Original unique glowing mochi-cloud sprite
    case pebble  // Belly-sliding penguin
    case mochi   // Playful ledge-climbing cat
    case pip     // Fluttering little bird
    case nibbles // Quick-scurrying mouse

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .bloop:   return "Bloop"
        case .pebble:  return "Pebble"
        case .mochi:   return "Mochi"
        case .pip:     return "Pip"
        case .nibbles: return "Nibbles"
        }
    }

    public var subtitle: String {
        switch self {
        case .bloop:   return "Original Mochi-Sprite"
        case .pebble:  return "Belly-Slide Penguin"
        case .mochi:   return "Ledge-Climbing Cat"
        case .pip:     return "Flutter Bird"
        case .nibbles: return "Speedy Cheese Mouse"
        }
    }

    public var emoji: String {
        switch self {
        case .bloop:   return "✨"
        case .pebble:  return "🐧"
        case .mochi:   return "🐱"
        case .pip:     return "🐦"
        case .nibbles: return "🐭"
        }
    }

    public var favoriteSnackName: String {
        switch self {
        case .bloop:   return "Roti & Chai"
        case .pebble:  return "Tiny Fish"
        case .mochi:   return "Fish Biscuit"
        case .pip:     return "Berry Seeds"
        case .nibbles: return "Cheddar Bite"
        }
    }

    /// Horizontal walking speed in points per second.
    public var walkSpeed: Double {
        switch self {
        case .bloop:   return 68
        case .pebble:  return 56
        case .mochi:   return 78
        case .pip:     return 70
        case .nibbles: return 96
        }
    }

    /// Vertical climbing speed along window sides in points per second.
    public var climbSpeed: Double {
        switch self {
        case .bloop:   return 62
        case .pebble:  return 44
        case .mochi:   return 82
        case .pip:     return 74
        case .nibbles: return 88
        }
    }

    /// Maximum jump impulse height in points.
    public var maxJumpHeight: Double {
        switch self {
        case .bloop:   return 175
        case .pebble:  return 125
        case .mochi:   return 215
        case .pip:     return 280
        case .nibbles: return 165
        }
    }

    /// Whether this species glides/flutters gently on high drops instead of pulling a parachute.
    public var naturalGlider: Bool {
        self == .pip
    }

    /// Whether this species performs playful belly-slides on long flat ledges.
    public var canBellySlide: Bool {
        self == .pebble || self == .bloop
    }

    /// Base voice frequency (Hz) for procedural sound synthesis.
    public var basePitchHz: Double {
        switch self {
        case .bloop:   return 520
        case .pebble:  return 430
        case .mochi:   return 600
        case .pip:     return 880
        case .nibbles: return 760
        }
    }
}
