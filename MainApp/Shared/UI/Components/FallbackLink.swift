//
//  FallbackLink.swift
//  MainApp
//
//  Created by ensan on 2020/11/19.
//  Copyright © 2020 ensan. All rights reserved.
//

import SwiftUI

struct FallbackLink: View {
    @State private var showAlert = false
    private let title: LocalizedStringKey
    private let url: URL

    init(_ title: LocalizedStringKey, destination: String) {
        self.title = title
        self.url = URL(string: destination)!
    }

    init(_ title: LocalizedStringKey, destination: URL) {
        self.title = title
        self.url = destination
    }

    init(verbatim title: String, destination: String) {
        self.title = LocalizedStringKey("\(title)")
        self.url = URL(string: destination)!
    }

    var body: some View {
        Button {
            // 外部ブラウザでURLを開く
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            } else {
                self.showAlert = true
            }
        } label: {
            Label(title, systemImage: "arrow.up.forward.square")
        }
        .alert("ブラウザを開けませんでした", isPresented: $showAlert) {
            Button("OK") {
                UIPasteboard.general.string = url.absoluteString
                self.showAlert = false
            }
        } message: {
            Text("URLをコピーします。")
        }
    }
}
