//
//  TabBarButton.swift
//
//
//  Created by miwa on 2023/10/05.
//

import SwiftUI

/// 予測候補などを表示しているときに、タブバーを開くボタン。
struct TabBarButton<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    @Environment(\.userActionManager) private var action
    @Environment(VariableStates.self) private var variableStates

    var body: some View {
        KeyboardBarButton<Extension>(label: .azooKeyIcon) {
            self.action.registerAction(.setTabBar(.toggle), variableStates: variableStates)
        }
        .accessibilityLabel("タブバーを開く")
    }
}
