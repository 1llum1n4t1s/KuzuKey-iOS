import KeyboardViews
import SwiftUI

/// 今の入力方法。日本語と英語で違うときは両方を出す。
struct CurrentInputMethodLabel: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(KeyboardConfigurationState.self) private var keyboardConfiguration

    var body: some View {
        if keyboardConfiguration.japaneseLayout == keyboardConfiguration.englishLayout {
            Text(keyboardConfiguration.japaneseLayout.label)
        } else {
            VStack(alignment: dynamicTypeSize >= .xxLarge ? .leading : .trailing, spacing: 2) {
                Text("日本語 \(Text(keyboardConfiguration.japaneseLayout.label))")
                Text("英語 \(Text(keyboardConfiguration.englishLayout.label))")
            }
            .font(.footnote)
        }
    }
}
