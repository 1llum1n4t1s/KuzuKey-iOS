//
//  LargeButtonStyle.swift
//  LargeButtonStyle
//
//  Created by ensan on 2021/07/23.
//  Copyright © 2021 ensan. All rights reserved.
//

import SwiftUI

struct LargeButtonStyle<S: ShapeStyle>: ButtonStyle {
    private let backgroundStyle: S

    init(backgroundStyle: S) {
        self.backgroundStyle = backgroundStyle
    }

    init(backgroundColor: Color) where S == Color {
        self.backgroundStyle = backgroundColor
    }

    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        configuration
            .label
            .font(.body.bold())
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(backgroundStyle)
            }
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// 青いボタンに添える、控えめな操作。文字だけに見えるが、44pt の高さと幅いっぱいを押せる。
struct SecondaryLargeButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration
            .label
            .multilineTextAlignment(.center)
            .foregroundStyle(.tint)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

extension View {
    /// 画面でいちばん進めてほしい操作の、幅いっぱいの青いボタン。1画面に1つだけ置く。
    func primaryLargeButtonStyle() -> some View {
        self
            .buttonStyle(LargeButtonStyle(backgroundColor: .blue))
            .foregroundStyle(.white)
    }
}
