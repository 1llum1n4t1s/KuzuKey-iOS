import KeyboardThemes
import SwiftUI

/// 削除キーを滑らせる溝の形。キーの段に沿って左へ伸び、右端で上へ折れる。
private struct SlidingDeletionGroove: Shape {
    let keySize: CGSize
    let rise: CGFloat
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let branchX: CGFloat = rect.maxX - keySize.width
        let rowY: CGFloat = rect.minY + rise
        let innerRadius: CGFloat = max(0, min(cornerRadius, (branchX - rect.minX) / 2))
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + innerRadius, y: rowY))
        path.addArc(tangent1End: CGPoint(x: branchX, y: rowY), tangent2End: CGPoint(x: branchX, y: rect.minY), radius: innerRadius)
        path.addArc(tangent1End: CGPoint(x: branchX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY), radius: cornerRadius)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: cornerRadius)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: cornerRadius)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rowY), radius: cornerRadius)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rowY), tangent2End: CGPoint(x: branchX, y: rowY), radius: innerRadius)
        path.closeSubpath()
        return path
    }
}

/// 削除キーを押し続けるか滑らせている間に出す、窪んだ溝とつまみ。
/// 左へは、つまみが大きい目盛りを越えるたびに1文節ずつ消す範囲が広がる。上へは、シフトノブのように奥まで入れると「全部」になる。
struct SlidingDeletionTrack<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let width: CGFloat
    let keySize: CGSize
    /// 上へ折れた溝の長さ
    let rise: CGFloat
    /// つまみが左と上へ動いた距離
    let translation: CGSize
    /// 1段目が始まる距離
    let threshold: CGFloat
    /// 上へ滑らせて、全部を消そうとしているかどうか
    let deletesAll: Bool
    /// つまみの周りに見せる溝の幅。つまみを溝より小さくして、溝に収まって見えるようにする。
    static var knobInset: CGFloat { 3 }
    @Environment(Extension.Theme.self) private var theme
    @Environment(\.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var cornerRadius: CGFloat {
        min(9, keySize.height * 0.18)
    }

    private var knobSize: CGSize {
        CGSize(width: keySize.width - Self.knobInset * 2, height: keySize.height - Self.knobInset * 2)
    }

    private var groove: SlidingDeletionGroove {
        SlidingDeletionGroove(keySize: keySize, rise: rise, cornerRadius: cornerRadius)
    }

    private var accentColor: Color {
        theme.keyAccentColor ?? theme.textColor.color
    }

    /// 文字の色が明るいテーマは、背景が暗いとみなす
    private var isDark: Bool {
        let color = theme.textColor.color.resolve(in: environment)
        return (color.red + color.green + color.blue) / 3 > 0.5
    }

    private var knobX: CGFloat {
        deletesAll ? 0 : min(max(0, translation.width), max(0, width - keySize.width))
    }

    private var knobY: CGFloat {
        deletesAll ? rise : min(max(0, translation.height), rise)
    }

    /// つまみが通った側の色
    private var filled: some View {
        let color: Color = deletesAll ? .red : accentColor
        return Rectangle()
            .fill(Color.white.opacity(isDark ? 0 : 0.5))
            .overlay(color.opacity(isDark ? 0.4 : 0.22))
            .frame(width: deletesAll ? width : knobX + keySize.width, height: deletesAll ? keySize.height + rise : keySize.height + knobY)
    }

    /// 上の縁に影を落とし、下の縁を光らせて、窪んで見せる
    private var edges: some View {
        ZStack {
            groove
                .stroke(Color.black.opacity(isDark ? 0.8 : 0.45), lineWidth: 2.5)
                .blur(radius: 1.5)
                .offset(y: 1.5)
                .clipShape(groove)
            groove
                .stroke(Color.black.opacity(isDark ? 0.5 : 0.14), lineWidth: 0.5)
            groove
                .stroke(Color.white.opacity(isDark ? 0.18 : 0.7), lineWidth: 1)
                .offset(y: 1)
                .mask {
                    Rectangle()
                        .padding(-2)
                        .overlay { groove.blendMode(.destinationOut) }
                        .compositingGroup()
                }
        }
    }

    private var ticks: some View {
        let knobMinX: CGFloat = width - keySize.width - knobX
        let filledColor: Color = deletesAll ? .red : accentColor
        return Canvas { context, size in
            let origin: CGFloat = size.width - keySize.width / 2 - threshold
            let spacing: CGFloat = SlidingDeletion.stepWidth / 3
            var index = 0
            while true {
                let x: CGFloat = origin - spacing * CGFloat(index)
                guard x > cornerRadius else {
                    break
                }
                let isStep = index.isMultiple(of: 3)
                let isFilled = deletesAll || x > knobMinX
                let height: CGFloat = size.height * (isStep ? 0.36 : 0.18)
                let lineWidth: CGFloat = isStep ? 1.5 : 1
                let rect = CGRect(x: x - lineWidth / 2, y: (size.height - height) / 2, width: lineWidth, height: height)
                let color: Color = isFilled ? filledColor.opacity(isStep ? 0.7 : 0.5) : theme.textColor.color.opacity(isStep ? 0.45 : 0.3)
                context.fill(Path(rect), with: .color(color))
                index += 1
            }
        }
        .frame(width: width, height: keySize.height)
    }

    /// 溝の奥に書いた、上へ入れたときの行き先
    private var allLabel: some View {
        VStack(spacing: 1) {
            Image(systemName: "chevron.up")
                .font(.system(size: keySize.height * 0.2, weight: .semibold))
            Text(verbatim: "全部")
                .font(.system(size: keySize.height * 0.3, weight: .medium))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .foregroundStyle(theme.textColor.color.opacity(0.7))
        .frame(width: keySize.width, height: min(rise, keySize.height))
    }

    private var knobLabelColor: Color {
        if deletesAll {
            .white
        } else if theme.keyAccentColor == nil {
            theme.textColor.color
        } else {
            theme.keyAccentTextColor
        }
    }

    private var knob: some View {
        let shape = RoundedRectangle(cornerRadius: max(0, cornerRadius - Self.knobInset / 2))
        let fill: Color = deletesAll ? .red : theme.keyAccentColor ?? theme.pushedKeyFillColor.color
        return shape
            .fill(fill)
            .overlay {
                shape.strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.45), .clear, .black.opacity(0.3)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1.5
                )
            }
            .overlay {
                if theme.keyAccentColor == nil, !deletesAll {
                    shape.strokeBorder(theme.textColor.color, lineWidth: 2)
                }
            }
            .overlay {
                if deletesAll {
                    Text(verbatim: "全部")
                        .font(.system(size: min(knobSize.width, knobSize.height) * 0.42, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                } else {
                    Image(systemName: "delete.left")
                        .font(.system(size: min(knobSize.width, knobSize.height) * 0.5))
                }
            }
            .foregroundStyle(knobLabelColor)
            .compositingGroup()
            .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
            .frame(width: knobSize.width, height: knobSize.height)
            .padding(Self.knobInset)
    }

    var body: some View {
        groove
            .fill(Color.black.opacity(isDark ? 0.35 : 0.1))
            .overlay(alignment: .bottomTrailing) { filled.clipped() }
            .clipShape(groove)
            .overlay(alignment: .topTrailing) { allLabel }
            .overlay(alignment: .bottom) { ticks }
            .overlay { edges }
            .overlay(alignment: .bottomTrailing) {
                knob.offset(x: -knobX, y: -knobY)
            }
            .frame(width: width, height: keySize.height + rise)
            .animation(reduceMotion ? nil : .snappy(duration: 0.16), value: deletesAll)
            .animation(reduceMotion ? nil : .snappy(duration: 0.16), value: knobY > 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
