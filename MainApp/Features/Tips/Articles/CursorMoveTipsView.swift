//
//  CursorMoveTips.swift
//  MainApp
//
//  Created by ensan on 2020/10/19.
//  Copyright © 2020 ensan. All rights reserved.
//

import Foundation
import SwiftUI

struct CursorMoveTipsView: View {
    var body: some View {
        TipsContentView("カーソルを移動する") {
            TipsContentParagraph {
                Text("「空白」を長押しすると、カーソルバーが現れます。何も入力していないときは、上に並ぶ\(systemImage: "arrow.left.and.right")を押しても表示できます。")
                TipsImage(.moveCursor)
            }

            TipsContentParagraph {
                Text("\("黄色枠部分", color: .orange) \(systemImage: "circle.fill")に指を置いて左右になぞることでカーソルが滑らかに移動します。")
                Text("1文字ずつ移動したい場合は\("青枠部分", color: .blue)の\(systemImage: "chevron.left.2")部分または\(systemImage: "chevron.right.2")部分をタップすることでそれぞれの方向に1文字ずつ移動します。")
                Text("カーソルバーを消すには、右端の\(systemImage: "xmark.circle.fill")を押すか、入力/削除を行ってください。")
            }
        }
    }
}
