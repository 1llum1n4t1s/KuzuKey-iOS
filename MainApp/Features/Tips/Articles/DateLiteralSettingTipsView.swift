import SwiftUI

struct DateLiteralSettingTipsView: View {
    var body: some View {
        TipsArticleView(.dateTime) {
            Section {
                TipsStep(nil, "「きょう」「あした」「ことし」などと入力すると、候補に日付や年が出ます。")
                TipsStep(nil, "「いま」と入力すると、候補に現在の時刻が出ます。")
            }
        }
    }
}
