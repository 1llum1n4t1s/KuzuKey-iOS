//
//  HeaderIconView.swift
//  MainApp
//
//  Created by ensan on 2020/10/03.
//  Copyright © 2020 ensan. All rights reserved.
//

import KeyboardViews
import SwiftUI

struct HeaderLogoView: View {
    var body: some View {
        HStack(spacing: 6) {
            AzooKeyIcon(fontSize: 30, relativeTo: .title2)
            Text(verbatim: "KuzuKey")
                .font(.title2.bold())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("KuzuKeyのロゴ")
    }
}

#Preview {
    HeaderLogoView()
}
