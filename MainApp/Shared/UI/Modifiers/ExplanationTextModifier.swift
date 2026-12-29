import SwiftUI

extension Text {
    /// 項目名や操作の下に添える説明の文字。
    /// `View`に付けると、一覧の行に直接置いたときの色がわずかに変わるので、`Text`のまま返す。
    func explanationTextStyle() -> Text {
        self
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}
