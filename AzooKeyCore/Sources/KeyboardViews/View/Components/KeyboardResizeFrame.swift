import CoreGraphics

/// 大きさを変えている間の、キーボードの枠。
struct KeyboardResizeFrame: Equatable {
    var size: CGSize
    /// 画面の中央からの横のずれ
    var x: CGFloat
    /// 画面の下端からの余白
    var bottomOffset: CGFloat
}

/// 枠を動かせる範囲と、つまみを動かしたときの枠の計算。
struct KeyboardResizeBounds: Equatable {
    enum Handle: Hashable {
        case top, left, right
        /// 枠の中。大きさを変えずに動かす。
        case body
    }

    enum Alignment: CaseIterable {
        case left, full, right
    }

    /// 枠がちょうどよい位置に吸い付いている状態
    enum Snap {
        case left, right, center, bottom, defaultHeight
    }

    /// 上に並べるボタンの段の高さ。押せる高さ44ptに、枠とのすき間を足したもの。
    static let toolbarHeight: CGFloat = 52
    static let minimumWidth: CGFloat = 120
    static let snapDistance: CGFloat = 8

    let containerWidth: CGFloat
    let defaultHeight: CGFloat
    /// 枠の高さと下の余白を合わせた上限
    let maximumHeight: CGFloat

    /// 大きさを変えている間の、キーボード全体の高さ。
    /// 指を動かしている間に高さが変わると枠がずれるので、広げられる分を先に確保する。
    static func regionHeight(currentHeight: CGFloat, defaultHeight: CGFloat, screenHeight: CGFloat) -> CGFloat {
        let expandable = min(defaultHeight * 1.5, screenHeight * 0.9 - toolbarHeight)
        // 画面からはみ出すと、上に並べたボタンを押せない
        return min(toolbarHeight + max(currentHeight, expandable), screenHeight * 0.9)
    }

    /// 保存した枠が動かせる範囲を外れているときに、範囲の中へ収める。
    func fitted(_ frame: KeyboardResizeFrame) -> KeyboardResizeFrame {
        var result = frame
        result.size.width = clamp(frame.size.width, min(Self.minimumWidth, containerWidth), containerWidth)
        let limit = (containerWidth - result.size.width) / 2
        result.x = clamp(frame.x, -limit, limit)
        result.size.height = clamp(frame.size.height, minimumHeight, maximumHeight)
        result.bottomOffset = clamp(frame.bottomOffset, 0, maximumHeight - result.size.height)
        return result
    }

    private var minimumHeight: CGFloat {
        min(defaultHeight / 2, maximumHeight)
    }

    private func leftEdge(of frame: KeyboardResizeFrame) -> CGFloat {
        containerWidth / 2 + frame.x - frame.size.width / 2
    }

    private func clamp(_ value: CGFloat, _ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
        max(lower, min(value, upper))
    }

    private func snapped(_ value: CGFloat, to target: CGFloat) -> CGFloat {
        abs(value - target) <= Self.snapDistance ? target : value
    }

    func frame(dragging handle: Handle, from start: KeyboardResizeFrame, by translation: CGSize) -> KeyboardResizeFrame {
        let start = fitted(start)
        var frame = start
        let left = leftEdge(of: start)
        let right = left + start.size.width
        switch handle {
        case .top:
            let height = snapped(start.size.height - translation.height, to: defaultHeight)
            frame.size.height = clamp(height, minimumHeight, maximumHeight - start.bottomOffset)
        case .left:
            let edge = clamp(snapped(left + translation.width, to: 0), 0, right - Self.minimumWidth)
            setEdges(of: &frame, left: edge, right: right)
        case .right:
            let edge = clamp(snapped(right + translation.width, to: containerWidth), left + Self.minimumWidth, containerWidth)
            setEdges(of: &frame, left: left, right: edge)
        case .body:
            let limit = max(0, (containerWidth - start.size.width) / 2)
            let x = clamp(start.x + translation.width, -limit, limit)
            frame.x = [-limit, limit, 0].first { abs(x - $0) <= Self.snapDistance } ?? x
            let offset = snapped(start.bottomOffset - translation.height, to: 0)
            frame.bottomOffset = clamp(offset, 0, max(0, maximumHeight - start.size.height))
        }
        return frame
    }

    private func setEdges(of frame: inout KeyboardResizeFrame, left: CGFloat, right: CGFloat) {
        frame.size.width = right - left
        frame.x = (left + right - containerWidth) / 2
    }

    /// 片側に寄せるか、幅いっぱいに広げる。すでに幅を縮めているときは、その幅のまま寄せる。
    func frame(_ frame: KeyboardResizeFrame, aligned alignment: Alignment) -> KeyboardResizeFrame {
        var result = frame
        if alignment == .full {
            result.size.width = containerWidth
            result.x = 0
            return result
        }
        if self.alignment(of: frame) == .full {
            result.size.width = max(min(Self.minimumWidth, containerWidth), containerWidth * 0.82)
        }
        let limit = max(0, (containerWidth - result.size.width) / 2)
        result.x = alignment == .left ? -limit : limit
        return result
    }

    func alignment(of frame: KeyboardResizeFrame) -> Alignment? {
        // 計算の誤差を同じ位置とみなす
        if frame.size.width >= containerWidth - 0.1 {
            return .full
        }
        let limit = (containerWidth - frame.size.width) / 2
        if abs(frame.x + limit) <= 0.1 {
            return .left
        }
        return abs(frame.x - limit) <= 0.1 ? .right : nil
    }

    var defaultFrame: KeyboardResizeFrame {
        .init(size: .init(width: containerWidth, height: defaultHeight), x: 0, bottomOffset: 0)
    }

    func isDefaultHeight(_ frame: KeyboardResizeFrame) -> Bool {
        abs(frame.size.height - defaultHeight) <= 0.1
    }

    func isDefault(_ frame: KeyboardResizeFrame) -> Bool {
        alignment(of: frame) == .full && isDefaultHeight(frame) && frame.bottomOffset <= 0.1
    }

    func snaps(of frame: KeyboardResizeFrame) -> Set<Snap> {
        var snaps: Set<Snap> = []
        let left = leftEdge(of: frame)
        if left <= 0.1 {
            snaps.insert(.left)
        }
        if left + frame.size.width >= containerWidth - 0.1 {
            snaps.insert(.right)
        }
        if abs(frame.x) <= 0.1 {
            snaps.insert(.center)
        }
        if frame.bottomOffset <= 0.1 {
            snaps.insert(.bottom)
        }
        if isDefaultHeight(frame) {
            snaps.insert(.defaultHeight)
        }
        return snaps
    }
}
