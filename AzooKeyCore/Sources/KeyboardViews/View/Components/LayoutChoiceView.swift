import SwiftUI

/// 初めて開いたときに、日本語と英語の入力方法を順に選んでもらう画面。
/// 途中で閉じたときに次も最初から選べるように、2つとも選び終えてから保存する。
@MainActor
struct LayoutChoiceView<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    enum Step {
        case japanese, english
    }

    @Environment(VariableStates.self) private var variableStates
    @Environment(\.userActionManager) private var action
    @State var step: Step = .japanese
    @State private var japaneseLayout = Extension.SettingProvider.japaneseKeyboardLayout
    @State private var englishLayout = Extension.SettingProvider.englishKeyboardLayout
    let onFinish: () -> Void

    private var isWide: Bool {
        variableStates.containerWidth >= 600
    }

    var body: some View {
        Group {
            if isWide {
                HStack(spacing: 24) {
                    VStack(spacing: 12) {
                        title
                        hint
                        buttons
                    }
                    .frame(width: 240)
                    choices
                        .frame(maxWidth: 480, maxHeight: 200)
                }
            } else {
                VStack(spacing: 8) {
                    title
                    choices
                    hint
                    buttons
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            // 後ろのキーを押せないように、全体を覆う
            let radius: CGFloat = if #available(iOS 26, *), variableStates.keyboardOrientation == .vertical { 28 } else { 0 }
            UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius)
                .fill(Color(white: 0.15))
        }
        // 枠の大きさが決まっているので、大きすぎる文字は止める
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityAddTraits(.isModal)
    }

    private var title: some View {
        Text(step == .japanese ? "日本語の入力方法" : "英語の入力方法")
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
    }

    private var hint: some View {
        Text("設定ボタンから、いつでも変えられます")
            .font(.caption)
            .foregroundStyle(.white.opacity(0.8))
            .lineLimit(isWide ? 2 : 1)
            .minimumScaleFactor(0.7)
    }

    private var selection: LanguageLayout {
        step == .japanese ? japaneseLayout : englishLayout
    }

    private var choices: some View {
        HStack(spacing: 12) {
            ForEach([LanguageLayout.flick, .qwerty], id: \.self) { layout in
                choice(layout)
            }
        }
    }

    private func choice(_ layout: LanguageLayout) -> some View {
        let isSelected = layout == selection
        return Button {
            KeyboardFeedback<Extension>.tabOrOtherKey()
            if step == .japanese {
                japaneseLayout = layout
                // 英語も同じ入力方法を使う人が多いので、先に合わせておく
                englishLayout = layout
            } else {
                englishLayout = layout
            }
        } label: {
            VStack(spacing: 4) {
                LayoutSample(rows: LayoutSample.rows(layout: layout, isJapanese: step == .japanese))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(isSelected ? Color.blue : .clear, lineWidth: 3)
                    }
                Label {
                    Text(layout == .flick ? "フリック入力" : "ローマ字入力")
                } icon: {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                }
                .font(.subheadline.weight(isSelected ? .bold : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(layout == .flick ? "フリック入力" : "ローマ字入力"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            if step == .english {
                Button {
                    KeyboardFeedback<Extension>.tabOrOtherKey()
                    step = .japanese
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.2), in: Capsule())
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("戻る"))
            }
            Button {
                KeyboardFeedback<Extension>.tabOrOtherKey()
                if step == .japanese {
                    step = .english
                } else {
                    save()
                }
            } label: {
                Text(step == .japanese ? "次へ" : "完了")
                    .font(.headline)
                    .frame(maxWidth: 320)
                    .frame(height: 44)
                    .background(.blue, in: Capsule())
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
    }

    private func save() {
        Extension.SettingProvider.setJapaneseKeyboardLayout(japaneseLayout)
        Extension.SettingProvider.setEnglishKeyboardLayout(englishLayout)
        variableStates.keyboardLayoutDidChange()
        action.notifySettingsChanged()
        onFinish()
    }
}

/// 入力方法の違いが分かる、小さなキーボードの見本。
private struct LayoutSample: View {
    struct Key: Hashable {
        var label: String
        var isSpecial = false
        var width: CGFloat = 1
    }

    let rows: [[Key]]

    static func rows(layout: LanguageLayout, isJapanese: Bool) -> [[Key]] {
        func special(_ label: String, width: CGFloat = 1) -> Key {
            Key(label: label, isSpecial: true, width: width)
        }
        func keys(_ labels: [String]) -> [Key] {
            labels.map { Key(label: $0) }
        }
        func letters(_ text: String) -> [Key] {
            keys(text.map(String.init))
        }
        switch layout {
        case .flick:
            let labels = isJapanese
                ? [["あ", "か", "さ"], ["た", "な", "は"], ["ま", "や", "ら"], ["小", "わ", "、。"]]
                : [["@#/", "ABC", "DEF"], ["GHI", "JKL", "MNO"], ["PQRS", "TUV", "WXYZ"], ["a/A", "'\"()", ".,?!"]]
            let left = ["→", "123", isJapanese ? "ABC" : "あいう", "カナ"]
            let right = ["⌫", "空白", "改行", ""]
            return labels.indices.map { index in
                [special(left[index])] + keys(labels[index]) + [special(right[index])]
            }
        case .qwerty:
            return [
                letters("qwertyuiop"),
                letters(isJapanese ? "asdfghjklー" : "asdfghjkl"),
                [special("", width: 1.4)] + letters("zxcvbnm") + [special("⌫", width: 1.4)],
                [special(isJapanese ? "ABC" : "あいう", width: 1.5), special("123", width: 1.5), Key(label: "空白", width: 4), special("改行", width: 2)],
            ]
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let spacing: CGFloat = 2
            VStack(spacing: spacing) {
                ForEach(rows.indices, id: \.self) { rowIndex in
                    let row = rows[rowIndex]
                    // 段ごとの幅の合計が違っても、一番長い段に合わせてキーの幅をそろえる
                    let columns = rows.map { $0.reduce(0) { $0 + $1.width } }.max() ?? 1
                    let unit = max(0, proxy.size.width - spacing * CGFloat(row.count - 1)) / columns
                    HStack(spacing: spacing) {
                        ForEach(row.indices, id: \.self) { index in
                            key(row[index])
                                .frame(width: unit * row[index].width)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(6)
        .background(Color(white: 0.82), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true)
    }

    private func key(_ key: Key) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(Color(white: key.isSpecial ? 0.68 : 1))
            .overlay {
                Text(verbatim: key.label)
                    .font(.system(size: 11))
                    .foregroundStyle(.black)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 1)
            }
    }
}
