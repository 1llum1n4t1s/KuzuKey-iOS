import CoreGraphics

struct CursorBarState: Equatable, Sendable {
    struct Step: Equatable {
        var distance: Int
        var leavesLine: Bool
    }

    private(set) var displayLeftIndex = 0
    private(set) var displayRightIndex = 0
    private(set) var line: [String] = []
    private var itemCount = 0

    var centerIndex: Int {
        displayLeftIndex + itemCount / 2
    }

    mutating func updateItemCount(viewWidth: CGFloat, itemWidth: CGFloat) {
        itemCount = (Int(viewWidth / itemWidth) >> 1) << 1
    }

    private static func content(leftText: String, rightText: String) -> (line: [String], center: Int) {
        var left = leftText.map { String($0) }
        if let index = left.firstIndex(of: "\n"), index != left.endIndex - 1 {
            left.removeFirst(index + 1)
        }
        return (left + rightText.map { String($0) } + ["⏎"], left.count)
    }

    func showsSameLine(leftText: String, rightText: String) -> Bool {
        Self.content(leftText: leftText, rightText: rightText).line == line
    }

    @discardableResult
    mutating func updateLine(leftText: String, rightText: String) -> Bool {
        let previous = self
        let content = Self.content(leftText: leftText, rightText: rightText)
        line = content.line
        place(center: content.center)
        return self != previous
    }

    private mutating func place(center: Int) {
        displayLeftIndex = center - itemCount / 2
        displayRightIndex = displayLeftIndex + itemCount
    }

    func item(at index: Int) -> String {
        line.indices.contains(index) ? line[index] : ""
    }

    mutating func step(_ count: Int) -> Step {
        let center = centerIndex
        let target = min(max(center + count, 0), max(line.count - 1, 0))
        guard target != center else {
            return Step(distance: count.signum(), leavesLine: true)
        }
        place(center: target)
        return Step(distance: target - center, leavesLine: false)
    }

    func distance(toTapped index: Int) -> Int {
        if index < 0 {
            -1
        } else if line.count <= index {
            1
        } else {
            index - centerIndex
        }
    }
}

struct CursorDrag: Equatable {
    static let activationDistance: CGFloat = 6
    static let pointsPerCharacter: CGFloat = 12
    private static let steppingProgress: CGFloat = 0.6

    private var lastX: CGFloat
    private(set) var progress: CGFloat = 0

    init(x: CGFloat) {
        lastX = x
    }

    mutating func advance(to x: CGFloat) -> Int {
        progress += (lastX - x) / Self.pointsPerCharacter
        lastX = x
        guard abs(progress) > Self.steppingProgress else {
            return 0
        }
        let steps = progress.rounded()
        progress -= steps
        return Int(steps)
    }
}
