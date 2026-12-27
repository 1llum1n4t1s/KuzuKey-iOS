//
//  ContactView.swift
//  MainApp
//
//  Created by ensan on 2020/11/19.
//  Copyright © 2020 ensan. All rights reserved.
//

import SwiftUI

struct ContactView: View {
    /// 「使い方」から開いたときは、一覧の行と同じ題にする
    var title: LocalizedStringResource = "お問い合わせ"

    var body: some View {
        Form {
            Section(footer: Text("お問い合わせ内容を選んでください。ブラウザでGitHubが開きます。")) {
                FallbackLink("不具合報告", destination: URL(string: "https://github.com/1llum1n4t1s/KuzuKey-iOS/issues/new?template=bug-report--%E4%B8%8D%E5%85%B7%E5%90%88%E3%81%AE%E5%A0%B1%E5%91%8A-.md")!)
                FallbackLink("機能の改善・追加", destination: URL(string: "https://github.com/1llum1n4t1s/KuzuKey-iOS/issues/new?template=feature-request--%E6%A9%9F%E8%83%BD%E3%81%AE%E6%8F%90%E6%A1%88-.md")!)
            }
            Section {
                FallbackLink("その他の質問・連絡など", destination: URL(string: "https://github.com/1llum1n4t1s/KuzuKey-iOS/issues/new?template=question--%E8%B3%AA%E5%95%8F-.md")!)
            }
        }
        .multilineTextAlignment(.leading)
        .navigationTitle(Text(title))
        .navigationBarTitleDisplayMode(.inline)

    }
}
