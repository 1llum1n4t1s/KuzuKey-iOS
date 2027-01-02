import SwiftUI

/// リキッドグラスのキーの描き方。
struct KeyGlassStyle: Equatable {
    var textColor: Color
    /// 確定キーのように、色で目立たせるキーかどうか
    var isAccent = false
    var isSpecial = false
    var isPressed = false
}

struct KeyBackground: View {
    var backgroundColor: Color
    var borderColor: Color
    var borderWidth: CGFloat
    var size: CGSize
    var shadow: (color: Color, radius: CGFloat, x: CGFloat, y: CGFloat)
    var blendMode: BlendMode
    var glass: KeyGlassStyle
    @Environment(\.usesLiquidGlass) private var usesLiquidGlass

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: min(9, size.height * 0.18))
    }

    var body: some View {
        if #available(iOS 26, macOS 26, *), usesLiquidGlass {
            GlassSurface(fill: backgroundColor, borderColor: borderColor, borderWidth: borderWidth, shape: shape, style: glass)
                .frame(width: self.size.width, height: self.size.height)
        } else {
            shape
                .strokeAndFill(
                    fillContent: self.backgroundColor,
                    strokeContent: self.borderColor,
                    lineWidth: self.borderWidth
                )
                .frame(width: self.size.width, height: self.size.height)
                .compositingGroup()
                .shadow(
                    color: self.shadow.color,
                    radius: self.shadow.radius,
                    x: self.shadow.x,
                    y: self.shadow.y
                )
                .blendMode(self.blendMode)
        }
    }
}
