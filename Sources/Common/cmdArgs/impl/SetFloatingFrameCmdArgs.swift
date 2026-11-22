public struct SetFloatingFrameCmdArgs: CmdArgs {
    /*conforms*/ public var commonState: CmdArgsCommonState
    fileprivate init(rawArgs: StrArrSlice) { self.commonState = .init(rawArgs) }
    public static let parser: CmdParser<Self> = .init(
        kind: .setFloatingFrame,
        help: set_floating_frame_help_generated,
        flags: [
            "--window-id": windowIdSubArgParser(),
        ],
        posArgs: [
            newMandatoryPosArgParser(\.x, parseLength, placeholder: "<x>"),
            newMandatoryPosArgParser(\.y, parseLength, placeholder: "<y>"),
            newMandatoryPosArgParser(\.width, parseLength, placeholder: "<width>"),
            newMandatoryPosArgParser(\.height, parseLength, placeholder: "<height>"),
        ],
    )

    public var x: Lateinit<Length> = .uninitialized
    public var y: Lateinit<Length> = .uninitialized
    public var width: Lateinit<Length> = .uninitialized
    public var height: Lateinit<Length> = .uninitialized

    public init(rawArgs: [String], x: Length, y: Length, width: Length, height: Length) {
        self.commonState = .init(rawArgs.slice)
        self.x = .initialized(x)
        self.y = .initialized(y)
        self.width = .initialized(width)
        self.height = .initialized(height)
    }

    /// A length along one axis of the work area: the monitor's visible rect within the outer gaps
    public enum Length: Equatable, Sendable {
        case points(Double)
        case percent(Double)

        public func resolve(in extent: Double) -> Double {
            switch self {
                case .points(let points): points
                case .percent(let percent): extent * percent / 100
            }
        }

        var isPositive: Bool {
            switch self {
                case .points(let it), .percent(let it): it > 0
            }
        }
    }
}

func parseSetFloatingFrameCmdArgs(_ args: StrArrSlice) -> ParsedCmd<SetFloatingFrameCmdArgs> {
    parseSpecificCmdArgs(SetFloatingFrameCmdArgs(rawArgs: args), args)
        .filter("<width> and <height> must be positive") { $0.width.val.isPositive && $0.height.val.isPositive }
}

private func parseLength(i: PosArgParserInput) -> ParsedCliArgs<SetFloatingFrameCmdArgs.Length> {
    let isPercent = i.arg.hasSuffix("%")
    let number = isPercent ? String(i.arg.dropLast()) : i.arg
    return if number.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }), let value = Double(number) {
        .succ(isPercent ? .percent(value) : .points(value), advanceBy: 1)
    } else {
        .fail("\(i.arg.singleQuoted) must be a number of points (800) or a percentage of the work area (60%)", advanceBy: 1)
    }
}
