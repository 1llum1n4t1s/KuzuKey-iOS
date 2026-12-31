import SwiftUI

/// リキッドグラスのキーの描き方。
struct KeyGlassStyle: Equatable {
    var textColor: Color
    /// 確定キーのように、色で目立たせるキーかどうか
    var isAccent: Bool
    var isPressed: Bool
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
            GlassKeyBackground(fill: backgroundColor, isBlended: blendMode != .normal, borderColor: borderColor, borderWidth: borderWidth, shape: shape, style: glass)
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

@available(iOS 26, macOS 26, *)
private struct GlassKeyBackground: View {
    let fill: Color
    /// 背景と混ぜる前提の、そのままでは濃すぎる色かどうか
    let isBlended: Bool
    let borderColor: Color
    let borderWidth: CGFloat
    let shape: RoundedRectangle
    let style: KeyGlassStyle
    @Environment(\.self) private var environment

    /// 文字が明るい着せ替えは、端末の外観モードに関わらず暗いガラスにして、文字を読めるようにする
    private var glassColorScheme: ColorScheme {
        let color = style.textColor.resolve(in: environment)
        return (color.red + color.green + color.blue) / 3 > 0.5 ? .dark : .light
    }

    var body: some View {
        // ガラスの明るさを変えても色が変わらないよう、先に決めておく
        let resolved = fill.resolve(in: environment)
        // 見えない地のキーと、溝に替わっている間の削除キーには、ガラスも出さない
        // 中身が空になると、上に重ねたタッチの受け口も外れて、押している途中で取り消されるので、ZStack で枠を残す
        ZStack {
            if resolved.opacity > 0.01 {
                // アクセントは、上の文字が読めるように濃いまま残す
                let tint: Color = style.isAccent ? Color(resolved) : Color(resolved).opacity(isBlended ? 0.12 : 0.4)
                Color.clear
                    .glassEffect(.regular.tint(tint), in: shape)
                    .environment(\.colorScheme, glassColorScheme)
                    .overlay {
                        // 色を薄く載せるので、押したキーの色の差だけでは分からない
                        if style.isPressed, !style.isAccent {
                            shape.fill(style.textColor.opacity(0.15))
                        }
                    }
                    .overlay {
                        shape.stroke(borderColor, lineWidth: borderWidth)
                    }
            }
        }
    }
}
