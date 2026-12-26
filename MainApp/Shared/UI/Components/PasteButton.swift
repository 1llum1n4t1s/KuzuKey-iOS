//
//  PasteButton.swift
//  MainApp
//
//  Created by ensan on 2020/12/07.
//  Copyright © 2020 ensan. All rights reserved.
//

import SwiftUI

struct PasteButton: View {
    @Binding private var text: String

    init(_ text: Binding<String>) {
        self._text = text
    }

    var body: some View {
        Button {
            if let string = UIPasteboard.general.string {
                text = string
            }
        } label: {
            Image(systemName: "doc.on.clipboard")
        }
    }
}

struct PasteLongPressButton: View {
    @Binding private var text: String

    init(_ text: Binding<String>) {
        self._text = text
    }

    var body: some View {
        Image(systemName: "doc.on.clipboard")
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
            .onLongPressGesture(minimumDuration: 0.5) {
                paste()
            }
            .foregroundStyle(.accentColor)
            .accessibilityElement()
            .accessibilityLabel(Text("ペースト"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                paste()
            }
    }

    private func paste() {
        if let string = UIPasteboard.general.string {
            MainAppFeedback.success()
            text = string
        }
    }
}
