//
//  OneHandedModeTips.swift
//  MainApp
//
//  Created by ensan on 2021/03/13.
//  Copyright © 2021 ensan. All rights reserved.
//

import Foundation
import SwiftUI

struct OneHandedModeTipsView: View {
    var body: some View {
        TipsContentView("片手モードを利用する") {
            TipsContentParagraph {
                Text("KuzuKeyでは片手モードを利用可能です。")
            }
            TipsContentParagraph {
                Text("何も入力していないときに、キーボードの上に並ぶ\(systemImage: "aspectratio")をタップします。")
                TipsImage(.oneHandedMode1)
            }
            TipsContentParagraph {
                Text("キーボードの上に「完了」などのボタンが並び、キーボードが枠で囲まれます。左右の端をドラッグすると幅が、上の端をドラッグすると高さが変わります。")
                Text("枠の中をドラッグすると、好きな位置に動かせます。\(systemImage: "keyboard.onehanded.left")と\(systemImage: "keyboard.onehanded.right")をタップすると、片側に寄せられます。")
            }
            TipsContentParagraph {
                Text("「完了」をタップすると、その大きさで使えます。「リセット」をタップすると、最初の大きさに戻ります。")
                Text("\(systemImage: "aspectratio")を押すと再度編集できます。")
                Text("\(systemImage: "arrow.up.backward.and.arrow.down.forward")を押すと通常の両手モードに戻ります。")
            }
        }
    }
}
