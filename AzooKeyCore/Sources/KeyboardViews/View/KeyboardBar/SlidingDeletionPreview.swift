import SwiftUI

/// 削除キーを左へ滑らせている間、バーに出す消す範囲の見本。
/// 入力欄の文字には取り消し線を引けないので、ここで見せる。
struct SlidingDeletionPreview<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    let deletion: SlidingDeletion
    let height: CGFloat
    @Environment(Extension.Theme.self) private var theme

    private func line(_ text: String) -> Text {
        Text(verbatim: text.replacing(#/\R/#, with: "↵"))
    }

    /// 「全部」は、見えていない前後の文字も消す。一部の文字だけを見せると、残りが消えないように見える。
    private var deletesWholeField: Bool {
        deletion.deletesAll && !deletion.isSelection
    }

    var body: some View {
        HStack(spacing: 2) {
            if deletesWholeField {
                Text("入力欄の文字を全部消す")
                    .fontWeight(.medium)
                    .minimumScaleFactor(0.7)
            } else {
                line(deletion.remainingText)
                    .truncationMode(.head)
                Capsule()
                    .fill(theme.keyAccentColor ?? theme.resultTextColor.color)
                    .frame(width: 2, height: height * 0.5)
                line(deletion.deletedText)
                    .strikethrough(color: .red)
                    .opacity(0.6)
                    .truncationMode(.tail)
            }
        }
        .lineLimit(1)
        .keyboardFont(Extension.SettingProvider.keyboardFont.textFont(size: height * 0.38))
        .foregroundStyle(theme.resultTextColor.color)
        .padding(.leading, 12)
        .padding(.trailing, max(12, deletion.trailingInset))
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(deletesWholeField ? Text("入力欄の文字を全部消す") : Text(verbatim: deletion.deletedText))
    }
}

/// 削除キーを滑らせている間、消す範囲の見本に替える。元の表示の状態は保つ。
struct SlidingDeletionPreviewModifier<Extension: ApplicationSpecificKeyboardViewExtension>: ViewModifier {
    let height: CGFloat
    @Environment(VariableStates.self) private var variableStates

    func body(content: Content) -> some View {
        content
            .opacity(variableStates.slidingDeletion == nil ? 1 : 0)
            .overlay {
                if let deletion = variableStates.slidingDeletion {
                    SlidingDeletionPreview<Extension>(deletion: deletion, height: height)
                        .offset(y: variableStates.barContentOffset)
                }
            }
    }
}
