@testable import AppBundle
import Common
import Testing

@MainActor
@Suite(.serializedGlobally)
struct SetFloatingFrameCommandTest {
    init() { setUpWorkspacesForTests() }

    @Test func testParse() {
        testParseSingleCommandSucc(
            "set-floating-frame 20% 20% 60% 60%",
            SetFloatingFrameCmdArgs(rawArgs: [], x: .percent(20), y: .percent(20), width: .percent(60), height: .percent(60)),
        )
        testParseSingleCommandSucc(
            "set-floating-frame 0 12.5 800 50%",
            SetFloatingFrameCmdArgs(rawArgs: [], x: .points(0), y: .points(12.5), width: .points(800), height: .percent(50)),
        )
        assertNil(parseCommand("set-floating-frame --window-id 1 0 0 800 600").errorOrNil)

        testParseCommandFail("set-floating-frame 0 0 800", msg: "ERROR: Argument '<height>' is mandatory", exitCode: 2)
        testParseCommandFail(
            "set-floating-frame 0 2px 800 600",
            msg: "ERROR: '2px' must be a number of points (800) or a percentage of the work area (60%)",
            exitCode: 2,
        )
        testParseCommandFail(
            "set-floating-frame 0 0 1e3 600",
            msg: "ERROR: '1e3' must be a number of points (800) or a percentage of the work area (60%)",
            exitCode: 2,
        )
        testParseCommandFail("set-floating-frame 0 0 0% 600", msg: "<width> and <height> must be positive", exitCode: 2)
    }

    @Test func testPercentagesAreOfTheAreaWithinOuterGaps() async throws {
        config.gaps = Gaps(inner: .zero, outer: .init(left: 10, bottom: 20, top: 40, right: 30))
        let window = TestWindow.new(id: 1, parent: Workspace.get(byName: name).floatingWindowsContainer)
        _ = window.focusWindow()

        let result = await parseCommand("set-floating-frame 20% 20% 60% 60%").cmdOrDie.run(.defaultEnv, .emptyStdin)
        assertEquals(result.exitCode.rawValue, 0)

        // Test monitor 1920x1080, so the area is x 10, y 40, width 1880, height 1020
        let rect = try #require(try await window.getAxRect(.cancellable))
        assertEquals(rect.topLeftX, 10 + 376)
        assertEquals(rect.topLeftY, 40 + 204)
        assertEquals(rect.width, 1128)
        assertEquals(rect.height, 612)
    }

    @Test func testPointsAreFromTheAreaTopLeftCorner() async throws {
        config.gaps = Gaps(inner: .zero, outer: .init(left: 10, bottom: 0, top: 40, right: 0))
        let window = TestWindow.new(id: 1, parent: Workspace.get(byName: name).floatingWindowsContainer)

        let result = await parseCommand("set-floating-frame --window-id 1 100 50 800 600").cmdOrDie.run(.defaultEnv, .emptyStdin)
        assertEquals(result.exitCode.rawValue, 0)

        let rect = try #require(try await window.getAxRect(.cancellable))
        assertEquals(rect.topLeftX, 110)
        assertEquals(rect.topLeftY, 90)
        assertEquals(rect.width, 800)
        assertEquals(rect.height, 600)
    }

    @Test func testFailsForTilingWindow() async {
        let window = TestWindow.new(id: 1, parent: Workspace.get(byName: name).rootTilingContainer)
        _ = window.focusWindow()

        let result = await parseCommand("set-floating-frame 20% 20% 60% 60%").cmdOrDie.run(.defaultEnv, .emptyStdin)
        assertEquals(result.exitCode.rawValue, BinaryExitCode.fail.rawValue)
        assertEquals(result.stderr, ["The window is non-floating"])
    }
}
