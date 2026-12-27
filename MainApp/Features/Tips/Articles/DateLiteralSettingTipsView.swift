import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct DateLiteralSettingTipsView: View {
    private static let formats = ["yyyy/MM/dd HH:mm", "M月d日(EEE)", "a h:mm", "'year='yyyy"]

    private static func example(_ format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = format
        return formatter.string(from: Date())
    }

    var body: some View {
        TipsArticleView(.dateTime) {
            Section {
                TipsStep(nil, "「きょう」「あした」「ことし」などと入力すると、候補に日付や年が出ます。")
            }
            Section {
                TipsStep(1, "ユーザ辞書を開き、右上の「＋」を押します。")
                TipsStep(2, "「いま」のような読みを付け、「時刻・ランダム変換」をオンにします。")
                TipsStep(3, "「時刻」を選び、用意された書式から選ぶか、自分で書きます。")
                NavigationLink("ユーザ辞書を開く") {
                    AzooKeyUserDictionaryView()
                }
            } header: {
                Text("時刻や、決めた書式で入れる")
            } footer: {
                Text("「ランダム」を選ぶと、整数、小数、決めた言葉のどれかを毎回選んで入れます。")
            }
            Section {
                ForEach(Self.formats, id: \.self) { format in
                    LabeledContent {
                        Text(verbatim: Self.example(format))
                    } label: {
                        Text(verbatim: format)
                            .monospaced()
                    }
                }
            } header: {
                Text("書式の例")
            } footer: {
                Text("HHは24時間表記の時、ssは秒、EEEは曜日、aは午前か午後です。Mを1文字にすると、1月は01ではなく1になります。そのまま出したい文字は ' で囲みます。")
            }
        }
    }
}
