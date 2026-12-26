//
//  AzooKeyIconView.swift
//  AzooKeyIconView
//
//  Created by ensan on 2021/07/22.
//  Copyright © 2021 ensan. All rights reserved.
//

import SwiftUI

/// KuzuKeyのアイコン。画像は`Designs.xcassets`の`azooKeyIcon`を使う。
public struct AzooKeyIcon: View {
    @ScaledMetric private var scaledSize: CGFloat
    private let fixedSize: CGFloat?

    /// 文字の大きさの設定に合わせて拡大する。
    public init(fontSize: CGFloat, relativeTo textStyle: Font.TextStyle = .body) {
        self._scaledSize = ScaledMetric(wrappedValue: fontSize, relativeTo: textStyle)
        self.fixedSize = nil
    }

    public init(fixedSize: CGFloat) {
        self._scaledSize = ScaledMetric(wrappedValue: fixedSize)
        self.fixedSize = fixedSize
    }

    public var body: some View {
        let size = fixedSize ?? scaledSize
        Image(decorative: "azooKeyIcon")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }
}
