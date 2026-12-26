import XCTest
@testable import DesklingCore

final class DesklingCoreTests: XCTestCase {
    func testQuartzToAppKitCoordinateConversion() {
        // Primary screen height = 1000.
        // A window 100pt from top with height 200pt occupies Quartz Y=[100, 300].
        // In AppKit (+Y up), its bottom is 1000 - 100 - 200 = 700, top is 900.
        let quartz = Rect2D(x: 50, y: 100, width: 400, height: 200)
        let appKit = Surface.convertQuartzToAppKit(quartzRect: quartz, primaryScreenHeight: 1000)

        XCTAssertEqual(appKit.x, 50, accuracy: 0.001)
        XCTAssertEqual(appKit.y, 700, accuracy: 0.001)
        XCTAssertEqual(appKit.maxY, 900, accuracy: 0.001)
        XCTAssertEqual(appKit.width, 400, accuracy: 0.001)
    }

    func testBallisticJumpSolverReachesLowerAndHigherBoxes() {
        let physics = PhysicsEngine()

        // High box to lower box jump
        let highStart = Vec2(x: 200, y: 500)
        let lowTarget = Vec2(x: 420, y: 240)
        let downVel = physics.computeJumpVelocity(from: highStart, to: lowTarget, species: .bloop)
        XCTAssertNotNil(downVel)
        XCTAssertGreaterThan(downVel!.x, 0)
        XCTAssertGreaterThan(downVel!.y, 0)

        // Low box to reachable higher box jump
        let upVel = physics.computeJumpVelocity(from: Vec2(x: 200, y: 200), to: Vec2(x: 310, y: 340), species: .mochi)
        XCTAssertNotNil(upVel)
        XCTAssertGreaterThan(upVel!.y, 350)

        // Unreachably high ledge returns nil
        let impossible = physics.computeJumpVelocity(from: Vec2(x: 200, y: 100), to: Vec2(x: 240, y: 800), species: .pebble)
        XCTAssertNil(impossible)
    }

    func testLandingDetectionSelectsHighestCrossedSurface() {
        let physics = PhysicsEngine()
        let floor = Surface(id: "floor", kind: .screenFloor, frame: Rect2D(x: 0, y: 0, width: 1440, height: 1), label: "Floor")
        let box = Surface(id: "btn", kind: .uiBox, frame: Rect2D(x: 300, y: 200, width: 120, height: 40), label: "Submit")

        let landed = physics.findLandingSurface(
            x: 360,
            previousY: 255,
            nextY: 230,
            surfaces: [floor, box]
        )
        XCTAssertEqual(landed?.id, "btn")
    }

    func testWorldReactsToNewlyOpenedWindowAndSupportsMultiBuddy() {
        var settings = DesklingSettings.defaultSettings
        settings.activeRoster = [.bloop, .pebble]
        let world = DesklingWorld(worldBounds: Rect2D(x: 0, y: 0, width: 1440, height: 900), settings: settings)
        XCTAssertEqual(world.actors.count, 2)

        let floor = Surface(id: "floor", kind: .screenFloor, frame: Rect2D(x: 0, y: 0, width: 1440, height: 1), label: "Desktop")
        world.updateSurfaces([floor])

        // Let parachuting actors finish descending and settle on the floor
        for _ in 0..<420 {
            world.step(dt: 1.0 / 60.0)
        }
        // Force idle state on floor so new-window reaction is deterministic regardless of random antics
        for actor in world.actors {
            actor.state = .idle
        }

        // Open a new reachable window
        let safari = Surface(id: "win-42", kind: .windowTop, frame: Rect2D(x: 420, y: 10, width: 520, height: 110), label: "Safari")
        world.updateSurfaces([floor, safari])
        world.step(dt: 1.0 / 60.0)

        let reacted = world.actors.contains { $0.thoughtText?.contains("Safari") == true || $0.state == .jumping }
        XCTAssertTrue(reacted)
    }

    func testAppCategorization() {
        XCTAssertEqual(DesktopContext.categorize(appName: "Xcode", bundleID: "com.apple.dt.Xcode"), .coding)
        XCTAssertEqual(DesktopContext.categorize(appName: "Spotify", bundleID: "com.spotify.client"), .music)
        XCTAssertEqual(DesktopContext.categorize(appName: "VLC", bundleID: nil), .video)
    }

    func testDropSnapOntoIconBarAndHangableText() {
        let icon = Surface(id: "icon-1", kind: .iconOrLogo, frame: Rect2D(x: 200, y: 400, width: 64, height: 64), label: "Finder Icon")
        let bar = Surface(id: "bar-1", kind: .bar, frame: Rect2D(x: 300, y: 500, width: 260, height: 32), label: "Search Bar")
        let letters = Surface(id: "txt-1", kind: .textLine, frame: Rect2D(x: 400, y: 600, width: 140, height: 28), label: "Hello World")

        let actor = DesklingActor(species: .bloop, startPosition: Vec2(x: 230, y: 470))
        actor.beginDrag(at: Vec2(x: 230, y: 470)) { _ in }
        actor.endDrag(snappedSurface: icon, characterSize: 48)
        XCTAssertEqual(actor.state, .huggingLogo)
        XCTAssertEqual(actor.currentSurfaceID, "icon-1")

        actor.beginDrag(at: Vec2(x: 340, y: 536)) { _ in }
        actor.endDrag(snappedSurface: bar, characterSize: 48)
        XCTAssertEqual(actor.state, .barSliding)

        actor.beginDrag(at: Vec2(x: 450, y: 615)) { _ in }
        actor.endDrag(snappedSurface: letters, characterSize: 48)
        XCTAssertEqual(actor.state, .hangingFromEdge)
    }

    func testAllNineSpeciesAndBilingualLocalization() {
        XCTAssertEqual(CharacterSpecies.allCases.count, 9)
        XCTAssertNotEqual(
            DesklingStrings.text(.parachuteRevenge, language: .english),
            DesklingStrings.text(.parachuteRevenge, language: .punjabi)
        )
        XCTAssertFalse(DesklingStrings.randomConversation(language: .punjabi).first.isEmpty)
    }

    func testStoryDirectorParachutePopAndWrestling() {
        var settings = DesklingSettings.defaultSettings
        settings.activeRoster = [.bloop, .koko]
        settings.language = .punjabi
        let world = DesklingWorld(worldBounds: Rect2D(x: 0, y: 0, width: 1440, height: 900), settings: settings)
        let floor = Surface(id: "floor", kind: .screenFloor, frame: Rect2D(x: 0, y: 0, width: 1440, height: 1), label: "Desktop")
        world.updateSurfaces([floor])

        world.triggerStory(.parachutePopRevenge)
        XCTAssertTrue(world.storyDirector.isBusy)

        // Advance past parachute pop (2.2s) -> should fire pellets & pop the parachute!
        for _ in 0..<150 {
            world.step(dt: 1.0 / 60.0)
        }
        XCTAssertTrue(world.actors.contains { $0.state == .plummeting || $0.state == .tripped || $0.state == .wrestling })

        // Trigger portal warp -> emits active portal
        world.portalWarpAll()
        XCTAssertFalse(world.portals.isEmpty)
    }
}
