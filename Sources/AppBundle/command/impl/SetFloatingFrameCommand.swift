import AppKit
import Common

struct SetFloatingFrameCommand: Command {
    let args: SetFloatingFrameCmdArgs
    /*conforms*/ let shouldResetClosedWindowsCache = false

    func run(_ env: CmdEnv, _ io: CmdIo) -> BinaryExitCode {
        guard let target = args.resolveTargetOrReportError(env, io) else { return .fail }
        guard let window = target.windowOrNil else { return .fail(io.err(noWindowIsFocused)) }
        guard case .floatingWindowsContainer = window.windowParentCases else {
            return .fail(io.err("The window is non-floating"))
        }
        // The rect that tiling windows share and that `fullscreen` fills
        let area = target.workspace.workspaceMonitorInfo.visibleRectPaddedByOuterGaps
        window.setAxFrame(
            Point(x: area.topLeftX + args.x.val.resolve(in: area.width), y: area.topLeftY + args.y.val.resolve(in: area.height)),
            CGSize(width: args.width.val.resolve(in: area.width), height: args.height.val.resolve(in: area.height)),
        )
        return .succ
    }
}
