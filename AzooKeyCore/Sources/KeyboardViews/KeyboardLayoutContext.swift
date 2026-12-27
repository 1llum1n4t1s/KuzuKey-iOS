import UIKit

public enum KeyboardLayoutIdiom: Equatable, Sendable {
    case phone
    case pad

    @MainActor
    public static var current: Self {
        UIDevice.current.userInterfaceIdiom == .pad ? .pad : .phone
    }
}

public struct KeyboardLayoutContext: Sendable {
    public var containerWidth: CGFloat
    public var orientation: KeyboardOrientation
    public var idiom: KeyboardLayoutIdiom
    /// QWERTYの文字の上に数字の段を出し、その分だけ全部の配列を高くするかどうか
    public var hasNumberRow: Bool

    public init(
        containerWidth: CGFloat,
        orientation: KeyboardOrientation,
        idiom: KeyboardLayoutIdiom,
        hasNumberRow: Bool = false
    ) {
        self.containerWidth = containerWidth
        self.orientation = orientation
        self.idiom = idiom
        self.hasNumberRow = hasNumberRow
    }
}
