import Foundation

/// High-level autonomous & interactive state machine for a Deskling character.
public enum BehaviorState: String, Codable, Sendable {
    case idle
    case walking
    case bellySliding
    case jumping
    case falling
    case parachuting
    case climbingLeftEdge
    case climbingRightEdge
    case sitting
    case eating
    case bathroom
    case sleeping
    case dragged
    case happyPet
    case waving
    case peeking
    case appReacting
    // v1.1 Creative & Hilarious Antics
    case sippingChai
    case detectiveInspect
    case paintingArt
    case discoDancing
    case pushups
    case fishing
    case tripped
    // v1.2 Shape-Aware UI Toy Interactions
    case hangingFromEdge
    case barSliding
    case buttonBouncing
    case huggingLogo
    // v2.0 Story Engine, Wrestling, Parachute Pop, Swimming & Portals!
    case swimmingAcross
    case portalDive
    case shootingParachute
    case plummeting
    case wrestling
    case liftingBuddy
    case bodySlammed
    case conversing
    case chasingCursor
    case cliffPeeking
}

/// Active desktop context inferred from frontmost application and live user activity.
public enum ActiveAppCategory: String, Codable, Sendable {
    case general
    case coding    // Xcode, VS Code, Terminal, Cursor, IntelliJ
    case video     // YouTube, VLC, QuickTime, TV, Netflix
    case music     // Spotify, Apple Music
    case writing   // Notes, Notion, Pages, Docs, Mail, Slack
    case browser   // Safari, Chrome, Arc, Firefox
}

public struct DesktopContext: Equatable, Sendable {
    public var activeAppName: String
    public var activeAppCategory: ActiveAppCategory
    public var userIdleSeconds: Double
    public var cursorPosition: Vec2
    public var cursorSpeed: Double
    public var isTypingFast: Bool
    public var isBatteryLow: Bool

    public init(
        activeAppName: String = "Finder",
        activeAppCategory: ActiveAppCategory = .general,
        userIdleSeconds: Double = 0,
        cursorPosition: Vec2 = .zero,
        cursorSpeed: Double = 0,
        isTypingFast: Bool = false,
        isBatteryLow: Bool = false
    ) {
        self.activeAppName = activeAppName
        self.activeAppCategory = activeAppCategory
        self.userIdleSeconds = userIdleSeconds
        self.cursorPosition = cursorPosition
        self.cursorSpeed = cursorSpeed
        self.isTypingFast = isTypingFast
        self.isBatteryLow = isBatteryLow
    }

    public static func categorize(appName: String, bundleID: String?) -> ActiveAppCategory {
        let lower = (appName + " " + (bundleID ?? "")).lowercased()
        if lower.contains("xcode") || lower.contains("code") || lower.contains("terminal")
            || lower.contains("iterm") || lower.contains("cursor") || lower.contains("warp")
            || lower.contains("jetbrains") || lower.contains("ghostty") {
            return .coding
        }
        if lower.contains("spotify") || lower.contains("music") || lower.contains("soundcloud") {
            return .music
        }
        if lower.contains("vlc") || lower.contains("quicktime") || lower.contains("youtube")
            || lower.contains("iina") || lower.contains("tv") {
            return .video
        }
        if lower.contains("notes") || lower.contains("notion") || lower.contains("pages")
            || lower.contains("slack") || lower.contains("mail") || lower.contains("obsidian") {
            return .writing
        }
        if lower.contains("safari") || lower.contains("chrome") || lower.contains("firefox")
            || lower.contains("arc") || lower.contains("brave") || lower.contains("edge") {
            return .browser
        }
        return .general
    }
}

/// Visual particle effect emitted by Deskling behaviors & stories.
public enum ParticleKind: String, Sendable {
    case crumb
    case heart
    case zzz
    case sparkle
    case sweat
    case musicNote
    case bathroomMist
    case popcorn
    case dustPuff
    case steam
    case rainbowStar
    case paintDot
    case dizzyStar
    case fishSplash
    // v2.0 Story Particles
    case popPellet
    case parachuteScrap
    case bubble
    case portalRing
    case powBurst
    case fireSpark
}

public struct Particle: Identifiable, Sendable {
    public let id: UUID
    public var kind: ParticleKind
    public var position: Vec2
    public var velocity: Vec2
    public var age: Double
    public var lifetime: Double
    public var size: Double
    public var rotation: Double
    public var colorIndex: Int

    public init(
        kind: ParticleKind,
        position: Vec2,
        velocity: Vec2,
        lifetime: Double,
        size: Double = 6,
        colorIndex: Int = 0
    ) {
        self.id = UUID()
        self.kind = kind
        self.position = position
        self.velocity = velocity
        self.age = 0
        self.lifetime = lifetime
        self.size = size
        self.rotation = Double.random(in: -0.4...0.4)
        self.colorIndex = colorIndex
    }

    public var progress: Double {
        min(max(age / max(lifetime, 0.001), 0), 1)
    }

    public var isExpired: Bool {
        age >= lifetime
    }
}

/// Active glowing teleport portal rendered in 2D/3D overlays during portal-dive stories.
public struct ActivePortal: Identifiable, Sendable {
    public let id = UUID()
    public var position: Vec2
    public var age: Double = 0
    public var lifetime: Double = 1.6
    public var isExit: Bool = false

    public init(position: Vec2, isExit: Bool = false, lifetime: Double = 1.6) {
        self.position = position
        self.isExit = isExit
        self.lifetime = lifetime
    }

    public var isExpired: Bool { age >= lifetime }
}

/// Sound cues emitted by the pure core engine and synthesized by the platform audio engine.
public enum SoundCue: Equatable, Sendable {
    case step(species: CharacterSpecies)
    case jump(species: CharacterSpecies)
    case land(species: CharacterSpecies)
    case parachuteOpen
    case munch(species: CharacterSpecies)
    case bathroomSplash
    case happyChirp(species: CharacterSpecies)
    case sleepyYawn
    case wave(species: CharacterSpecies)
    case grab
    case chaiSip
    case discoBeat
    case paintPop
    case fishCatch
    case tripBoing
    case pushupPop
    // v2.0 Story SFX
    case popShot
    case parachutePop
    case wrestlePow
    case splashSwim
    case portalWhoosh
    case chatBlip(species: CharacterSpecies)
}
