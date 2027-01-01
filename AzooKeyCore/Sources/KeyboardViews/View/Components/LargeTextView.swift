//
//  LargeTextView.swift
//  Keyboard
//
//  Created by ensan on 2020/09/21.
//  Copyright © 2020 ensan. All rights reserved.
//

import SwiftUI

@MainActor
struct LargeTextView: View {
    private let text: String
    @Binding private var isViewOpen: Bool
    @Environment(VariableStates.self) private var variableStates

    init(text: String, isViewOpen: Binding<Bool>) {
        self.text = text
        self._isViewOpen = isViewOpen
    }

    private var font: Font {
        Font.system(
            size: Design.largeTextViewFontSize(
                text,
                upsideComponent: variableStates.upsideComponent,
                context: variableStates.layoutContext
            ),
            weight: .regular,
            design: .serif
        )
    }

    var body: some View {
        VStack {
            ScrollView(.horizontal, showsIndicators: true, content: {
                Text(Design.fonts.forceJapaneseFont(text: text))
                    .font(font)
            })
            Button {
                isViewOpen = false
            } label: {
                Label("閉じる", systemImage: "xmark")
            }
            .dynamicTypeSize(...Design.maximumDynamicTypeSize)
            .frame(
                width: nil,
                height: Design.keyboardScreenHeight(
                    context: variableStates.layoutContext,
                    upsideComponent: variableStates.upsideComponent
                ) * 0.15
            )
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .bottom
        )
        .background(Color.background)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}
