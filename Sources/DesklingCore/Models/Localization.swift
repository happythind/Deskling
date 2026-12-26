import Foundation

/// User-selectable language for Deskling thought bubbles, buddy conversations, and story captions.
public enum AppLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case english = "en"
    case punjabi = "pa"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .english: return "English"
        case .punjabi: return "ਪੰਜਾਬੀ"
        }
    }
}

/// Complete bilingual (English / Punjabi) phrase bank for thoughts, fights, stories, and live reactions.
public enum DesklingStrings {
    public enum Key {
        case greeting(name: String)
        case whoaGrabbed
        case happyPet
        case parachuteOpen
        case parachuteShotCaller
        case parachutePopped
        case parachuteRevenge
        case wrestleStart
        case wrestleLift
        case wrestleSlammed
        case wrestleLaugh
        case swimStart
        case portalDive
        case portalEmerge
        case fishingHeading
        case fishingWaiting
        case fishingCaught
        case chaiTime
        case chaiBoosted
        case discoParty
        case detectiveScan(label: String)
        case detectiveClear
        case paintingArt
        case pushups
        case pushupsDone
        case comicTrip
        case comicTripRecover
        case snackBreak(snack: String)
        case bathroomSneak
        case bathroomDone
        case napTime
        case hangLetters
        case barSlide
        case buttonBounce
        case hugIcon
        case newWindow(label: String)
        case cliffPeek
        case cursorChase
        case earthquakeHold
        case fastTyping
        case appCoding
        case appMusic
        case appVideo
        case appWriting
        case appBrowser
        case strolling
        case jumpingDown
        case hoppingUp(label: String)
        case madeItClimb
        case pulledUp
    }

    public static func text(_ key: Key, language: AppLanguage) -> String {
        switch (key, language) {
        case (.greeting(let n), .english): return "Hi! I'm \(n)! ✨"
        case (.greeting(let n), .punjabi): return "ਸਤਿ ਸ੍ਰੀ ਅਕਾਲ! ਮੈਂ \(n) ਹਾਂ ✨"

        case (.whoaGrabbed, .english): return "Whoa! Put me down! 😮"
        case (.whoaGrabbed, .punjabi): return "ਓਏ ਹੌਲੀ! ਥੱਲੇ ਰੱਖੋ! 😮"

        case (.happyPet, .english): return "Hehe love that! ❤️"
        case (.happyPet, .punjabi): return "ਹਾਹਾ ਵਧੀਆ ਲੱਗਿਆ! ❤️"

        case (.parachuteOpen, .english): return "Parachute! ☂️"
        case (.parachuteOpen, .punjabi): return "ਪੈਰਾਸ਼ੂਟ ਖੁੱਲ੍ਹ ਗਿਆ! ☂️"

        case (.parachuteShotCaller, .english): return "Hehe target locked! 🎯"
        case (.parachuteShotCaller, .punjabi): return "ਹਾਹਾ ਨਿਸ਼ਾਨਾ ਪੱਕਾ! 🎯"

        case (.parachutePopped, .english): return "WAIT—MY CHUTE!! 💥"
        case (.parachutePopped, .punjabi): return "ਓਏ ਮੇਰਾ ਪੈਰਾਸ਼ੂਟ ਫੱਟ ਗਿਆ! 💥"

        case (.parachuteRevenge, .english): return "HEY! You popped my chute! 😤"
        case (.parachuteRevenge, .punjabi): return "ਓਏ! ਤੂੰ ਪੈਰਾਸ਼ੂਟ ਕਿਉਂ ਫਾੜਿਆ?! 😤"

        case (.wrestleStart, .english): return "Wrestling time! 🤼💥"
        case (.wrestleStart, .punjabi): return "ਆਜਾ ਕੁਸ਼ਤੀ ਕਰੀਏ! 🤼💥"

        case (.wrestleLift, .english): return "Up you go!! 💪"
        case (.wrestleLift, .punjabi): return "ਚੱਕ 'ਤਾ ਉੱਪਰ!! 💪"

        case (.wrestleSlammed, .english): return "Whoa! Good slam! 😵‍💫"
        case (.wrestleSlammed, .punjabi): return "ਵਾਹ! ਤਕੜਾ ਦਾਅ ਲਾਇਆ! 😵‍💫"

        case (.wrestleLaugh, .english): return "Haha rematch later! 😂"
        case (.wrestleLaugh, .punjabi): return "ਹਾਹਾ ਫਿਰ ਲੜਾਂਗੇ! 😂"

        case (.swimStart, .english): return "Swimming through screen! 🏊"
        case (.swimStart, .punjabi): return "ਸਕਰੀਨ 'ਚ ਤੈਰਨ ਚੱਲੇ! 🏊"

        case (.portalDive, .english): return "Into the portal! 🌀"
        case (.portalDive, .punjabi): return "ਪੋਰਟਲ 'ਚ ਵੜ ਗਿਆ! 🌀"

        case (.portalEmerge, .english): return "Ta-da! Teleport! ✨"
        case (.portalEmerge, .punjabi): return "ਲਓ ਜੀ ਆ ਗਿਆ! ✨"

        case (.fishingHeading, .english): return "Heading to the edge! 🎣"
        case (.fishingHeading, .punjabi): return "ਕਿਨਾਰੇ 'ਤੇ ਮੱਛੀ ਫੜਨ ਚੱਲੇ! 🎣"

        case (.fishingWaiting, .english): return "Deep cast… waiting 🎣"
        case (.fishingWaiting, .punjabi): return "ਡੂੰਘਾ ਕੰਡਾ ਸੁੱਟਿਆ… 🎣"

        case (.fishingCaught, .english): return "Caught a giant fish! 🐟"
        case (.fishingCaught, .punjabi): return "ਵੱਡੀ ਮੱਛੀ ਫਸ ਗਈ! 🐟"

        case (.chaiTime, .english): return "Hot Masala Chai! ☕"
        case (.chaiTime, .punjabi): return "ਗਰਮਾ-ਗਰਮ ਚਾਹ! ☕"

        case (.chaiBoosted, .english): return "Chai power! ⚡"
        case (.chaiBoosted, .punjabi): return "ਚਾਹ ਦਾ ਜੋਸ਼! ⚡"

        case (.discoParty, .english): return "Balle balle party! 🪩"
        case (.discoParty, .punjabi): return "ਬੱਲੇ-ਬੱਲੇ ਡਿਸਕੋ! 🪩"

        case (.detectiveScan(let l), .english): return "Inspecting \(l) 🔍"
        case (.detectiveScan(let l), .punjabi): return "\(l) ਦੀ ਜਾਸੂਸੀ 🔍"

        case (.detectiveClear, .english): return "All clear! ✅"
        case (.detectiveClear, .punjabi): return "ਸਭ ਠੀਕ-ਠਾਕ! ✅"

        case (.paintingArt, .english): return "Masterpiece! 🎨"
        case (.paintingArt, .punjabi): return "ਕਮਾਲ ਪੇਂਟਿੰਗ! 🎨"

        case (.pushups, .english): return "1… 2… 3… 💪"
        case (.pushups, .punjabi): return "ਇੱਕ… ਦੋ… ਤਿੰਨ… 💪"

        case (.pushupsDone, .english): return "So strong! 💪"
        case (.pushupsDone, .punjabi): return "ਪੂਰਾ ਤਕੜਾ ਹੋ ਗਿਆ! 💪"

        case (.comicTrip, .english): return "Oops! Tripped! 💫"
        case (.comicTrip, .punjabi): return "ਓਏ ਠੋਕਰ ਲੱਗ ਗਈ! 💫"

        case (.comicTripRecover, .english): return "Meant to do that! 😅"
        case (.comicTripRecover, .punjabi): return "ਮੈਂ ਜਾਣ ਕੇ ਡਿੱਗਿਆ ਸੀ! 😅"

        case (.snackBreak(let s), .english): return "Nom nom \(s) 🍽️"
        case (.snackBreak, .punjabi): return "ਰੋਟੀ-ਪਾਣੀ ਖਾਈਏ! 🍽️"

        case (.bathroomSneak, .english): return "Don't look! 🫣"
        case (.bathroomSneak, .punjabi): return "ਉਧਰ ਨਾ ਦੇਖਿਓ! 🫣"

        case (.bathroomDone, .english): return "Much better! 😌"
        case (.bathroomDone, .punjabi): return "ਆਹਾ, ਹੁਣ ਸਹੀ ਆ! 😌"

        case (.napTime, .english): return "Cozy nap… 💤"
        case (.napTime, .punjabi): return "ਥੋੜ੍ਹੀ ਨੀਂਦ ਆ ਗਈ… 💤"

        case (.hangLetters, .english): return "Hanging on letters! 🐒"
        case (.hangLetters, .punjabi): return "ਅੱਖਰਾਂ ਨਾਲ ਲਮਕ ਗਿਆ! 🐒"

        case (.barSlide, .english): return "Bar skateboard surf! 🛹"
        case (.barSlide, .punjabi): return "ਬਾਰ 'ਤੇ ਸਲਾਈਡ! 🛹"

        case (.buttonBounce, .english): return "Button trampoline! 🟢"
        case (.buttonBounce, .punjabi): return "ਬਟਨ 'ਤੇ ਟੱਪੋ! 🟢"

        case (.hugIcon, .english): return "My favorite icon! ⭐"
        case (.hugIcon, .punjabi): return "ਮੇਰਾ ਪਿਆਰਾ ਆਈਕਨ! ⭐"

        case (.newWindow(let l), .english): return "Ooh! \(l) ✨"
        case (.newWindow(let l), .punjabi): return "ਵਾਹ! ਨਵਾਂ \(l) ✨"

        case (.cliffPeek, .english): return "Whoa, long drop! 👀"
        case (.cliffPeek, .punjabi): return "ਓਏ ਬੜਾ ਡੂੰਘਾ ਕਿਨਾਰਾ! 👀"

        case (.cursorChase, .english): return "Catch that mouse! 🖱️"
        case (.cursorChase, .punjabi): return "ਮਾਊਸ ਫੜੋ! 🖱️"

        case (.earthquakeHold, .english): return "Whoa! Earthquake! 🫨"
        case (.earthquakeHold, .punjabi): return "ਓਏ ਭੂਚਾਲ ਆ ਗਿਆ! 🫨"

        case (.fastTyping, .english): return "Turbo typing! ⚡"
        case (.fastTyping, .punjabi): return "ਬੜੀ ਤੇਜ਼ ਟਾਈਪਿੰਗ! ⚡"

        case (.appCoding, .english): return "Fixing bugs! 💻"
        case (.appCoding, .punjabi): return "ਕੋਡਿੰਗ ਚੱਲ ਰਹੀ! 💻"

        case (.appMusic, .english): return "Vibing to music~ 🎵"
        case (.appMusic, .punjabi): return "ਗਾਣੇ ਦਾ ਮਜ਼ਾ~ 🎵"

        case (.appVideo, .english): return "Popcorn time! 🍿"
        case (.appVideo, .punjabi): return "ਪੌਪਕੌਰਨ ਟਾਈਮ! 🍿"

        case (.appWriting, .english): return "Nice writing ✍️"
        case (.appWriting, .punjabi): return "ਵਧੀਆ ਲਿਖ ਰਹੇ ✍️"

        case (.appBrowser, .english): return "Exploring web! 🌐"
        case (.appBrowser, .punjabi): return "ਨਵਾਂ ਕੁਝ ਲੱਭੀਏ! 🌐"

        case (.strolling, .english): return "Strolling around~"
        case (.strolling, .punjabi): return "ਘੁੰਮਦੇ-ਫਿਰਦੇ~"

        case (.jumpingDown, .english): return "Wheee! Jumping down!"
        case (.jumpingDown, .punjabi): return "ਹੂਈਈ! ਥੱਲੇ ਛਾਲ!"

        case (.hoppingUp(let l), .english): return "Hopping to \(l)!"
        case (.hoppingUp(let l), .punjabi): return "\(l) 'ਤੇ ਚੜ੍ਹ ਚੱਲੇ!"

        case (.madeItClimb, .english): return "Made it up! 🏔️"
        case (.madeItClimb, .punjabi): return "ਉੱਪਰ ਪਹੁੰਚ ਗਿਆ! 🏔️"

        case (.pulledUp, .english): return "Pulled up! 💪"
        case (.pulledUp, .punjabi): return "ਉੱਪਰ ਖਿੱਚ ਲਿਆ! 💪"
        }
    }

    /// Cute two-buddy back-and-forth conversations in English or Punjabi!
    public static func randomConversation(language: AppLanguage) -> (first: String, reply: String) {
        let pairsEN: [(String, String)] = [
            ("Hey! What's up? 👋", "Just surfing buttons! 🛹"),
            ("Wanna grab chai? ☕", "Always! Lead the way! ✨"),
            ("Did you see that cursor?", "Haha let's chase it! 🖱️"),
            ("Race you to the top!", "Bet! You're on! 🏃"),
            ("Are we working hard?", "Hardly working! 😂"),
            ("Nice ledge up here!", "Best view on Mac! 👀")
        ]
        let pairsPA: [(String, String)] = [
            ("ਕੀ ਹਾਲ ਆ ਯਾਰ? 👋", "ਪੂਰਾ ਘੈਂਟ! ਤੂੰ ਸੁਣਾ? ✨"),
            ("ਚਾਹ ਪੀਣੀ ਆ? ☕", "ਹਾਂਜੀ, ਗਰਮਾ-ਗਰਮ! 😋"),
            ("ਉਹ ਮਾਊਸ ਦੇਖਿਆ?", "ਹਾਹਾ ਆਜਾ ਫੜੀਏ! 🖱️"),
            ("ਉੱਪਰ ਵਾਲੇ ਬਾਕਸ ਦੀ ਰੇਸ?", "ਚੱਲ ਲੱਗ ਗਈ ਸ਼ਰਤ! 🏃"),
            ("ਕੰਮ ਵਧੀਆ ਚੱਲ ਰਿਹਾ?", "ਆਪਾਂ ਤਾਂ ਮੌਜਾਂ ਕਰਦੇ! 😂"),
            ("ਕਿਨਾਰੇ ਤੋਂ ਨਜ਼ਾਰਾ ਘੈਂਟ!", "ਸੱਚੀ, ਬੜਾ ਮਜ਼ਾ! 👀")
        ]
        let list = (language == .punjabi) ? pairsPA : pairsEN
        return list.randomElement() ?? ("Hi!", "Hello!")
    }
}
