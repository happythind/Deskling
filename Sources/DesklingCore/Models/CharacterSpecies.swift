import Foundation

/// Playable desktop companion species (9 distinct, expressive characters!).
public enum CharacterSpecies: String, CaseIterable, Codable, Identifiable, Sendable {
    case bloop   // Original glowing mochi-cloud sprite
    case pebble  // Belly-sliding penguin
    case mochi   // Playful ledge-climbing ginger cat
    case pip     // Fluttering sky-blue songbird
    case nibbles // Quick-scurrying cheese mouse
    case koko    // Acrobatic red panda ninja
    case zuzu    // Tiny baby dragon with fire sparks
    case boba    // Super-bouncy froggy with leaf hat
    case tiko    // Cute retro mini-bot with glowing heart screen

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .bloop:   return "Bloop"
        case .pebble:  return "Pebble"
        case .mochi:   return "Mochi"
        case .pip:     return "Pip"
        case .nibbles: return "Nibbles"
        case .koko:    return "Koko"
        case .zuzu:    return "Zuzu"
        case .boba:    return "Boba"
        case .tiko:    return "Tiko"
        }
    }

    public var subtitle: String {
        switch self {
        case .bloop:   return "Original Mochi-Sprite"
        case .pebble:  return "Belly-Slide Penguin"
        case .mochi:   return "Ledge-Climbing Cat"
        case .pip:     return "Flutter Songbird"
        case .nibbles: return "Speedy Cheese Mouse"
        case .koko:    return "Ninja Red Panda"
        case .zuzu:    return "Spark Baby Dragon"
        case .boba:    return "Mega-Hop Froggy"
        case .tiko:    return "Retro Mini-Bot"
        }
    }

    public var punjabiSubtitle: String {
        switch self {
        case .bloop:   return "ਚਮਕਦਾ ਮੋਚੀ-ਦੋਸਤ"
        case .pebble:  return "ਫਿਸਲਣ ਵਾਲਾ ਪੈਂਗਵਿਨ"
        case .mochi:   return "ਸ਼ਰਾਰਤੀ ਬਿੱਲੀ"
        case .pip:     return "ਉੱਡਦੀ ਚਿੜੀ"
        case .nibbles: return "ਤੇਜ਼ ਚੂਹਾ"
        case .koko:    return "ਨਿੰਜਾ ਰੈੱਡ ਪਾਂਡਾ"
        case .zuzu:    return "ਨਿੱਕਾ ਬੇਬੀ ਡ੍ਰੈਗਨ"
        case .boba:    return "ਉੱਚੀ ਛਾਲ ਡੱਡੂ"
        case .tiko:    return "ਕਿਊਟ ਮਿੰਨੀ-ਰੋਬੋਟ"
        }
    }

    public var emoji: String {
        switch self {
        case .bloop:   return "✨"
        case .pebble:  return "🐧"
        case .mochi:   return "🐱"
        case .pip:     return "🐦"
        case .nibbles: return "🐭"
        case .koko:    return "🦊"
        case .zuzu:    return "🐉"
        case .boba:    return "🐸"
        case .tiko:    return "🤖"
        }
    }

    public var favoriteSnackName: String {
        switch self {
        case .bloop:   return "Roti & Chai"
        case .pebble:  return "Tiny Fish"
        case .mochi:   return "Fish Biscuit"
        case .pip:     return "Berry Seeds"
        case .nibbles: return "Cheddar Bite"
        case .koko:    return "Bamboo Dumpling"
        case .zuzu:    return "Spicy Samosa"
        case .boba:    return "Honey Berry"
        case .tiko:    return "Battery Cookie"
        }
    }

    /// Horizontal walking speed in points per second.
    public var walkSpeed: Double {
        switch self {
        case .bloop:   return 72
        case .pebble:  return 60
        case .mochi:   return 82
        case .pip:     return 74
        case .nibbles: return 100
        case .koko:    return 94
        case .zuzu:    return 78
        case .boba:    return 84
        case .tiko:    return 76
        }
    }

    /// Vertical climbing speed along window sides in points per second.
    public var climbSpeed: Double {
        switch self {
        case .bloop:   return 64
        case .pebble:  return 48
        case .mochi:   return 88
        case .pip:     return 78
        case .nibbles: return 92
        case .koko:    return 98
        case .zuzu:    return 82
        case .boba:    return 90
        case .tiko:    return 72
        }
    }

    /// Maximum jump impulse height in points.
    public var maxJumpHeight: Double {
        switch self {
        case .bloop:   return 190
        case .pebble:  return 145
        case .mochi:   return 225
        case .pip:     return 290
        case .nibbles: return 175
        case .koko:    return 255
        case .zuzu:    return 275
        case .boba:    return 300
        case .tiko:    return 210
        }
    }

    /// Glides/flutters gently on high drops instead of pulling a parachute.
    public var naturalGlider: Bool {
        self == .pip || self == .zuzu
    }

    /// Performs playful belly-slides on wide flat ledges.
    public var canBellySlide: Bool {
        self == .pebble || self == .bloop || self == .koko
    }

    /// Base voice frequency (Hz) for procedural sound synthesis.
    public var basePitchHz: Double {
        switch self {
        case .bloop:   return 520
        case .pebble:  return 430
        case .mochi:   return 600
        case .pip:     return 880
        case .nibbles: return 760
        case .koko:    return 650
        case .zuzu:    return 470
        case .boba:    return 390
        case .tiko:    return 700
        }
    }
}
