//
//  ColorTools.swift
//  azooKey
//
//  Created by ensan on 2021/02/08.
//  Copyright © 2021 ensan. All rights reserved.
//

import Foundation
import SwiftUI

public enum ColorTools {
    public static func rgba(_ color: Color, process: (Double, Double, Double, Double) -> Color = {Color(hue: $0, saturation: $1, brightness: $2, opacity: $3)}) -> Color? {
        guard let rgba = components(color, in: CGColorSpace.displayP3) else {
            return nil
        }
        // R、GおよびBが0.0を最小量、1.0を最大値とする0.0から1.0の範囲にある
        let r = rgba[0]
        let g = rgba[1]
        let b = rgba[2]
        let a = rgba[3]
        return process(r, g, b, a)
    }

    /// 指定した色空間のRGBAの4成分。色の持つ色空間や成分数（グレースケールは2成分）は問わない
    public static func components(_ color: Color, in colorSpaceName: CFString) -> [CGFloat]? {
        guard let colorSpace = CGColorSpace(name: colorSpaceName),
              let converted = color.cgColor?.converted(to: colorSpace, intent: .defaultIntent, options: nil),
              let components = converted.components,
              components.count == 4 else {
            return nil
        }
        return components
    }

    public static func hsv(_ color: Color, process: (Double, Double, Double, Double) -> Color = {Color(hue: $0, saturation: $1, brightness: $2, opacity: $3)}) -> Color? {
        // `Color(hue:saturation:brightness:)`で組み立て直すので、sRGBで読む
        guard let rgba = components(color, in: CGColorSpace.sRGB) else {
            return nil
        }
        // R、GおよびBが0.0を最小量、1.0を最大値とする0.0から1.0の範囲にある
        let r = rgba[0]
        let g = rgba[1]
        let b = rgba[2]
        let a = rgba[3]

        let maxValue = max(max(r, g), b)
        let minValue = min(min(r, g), b)
        let sub = maxValue - minValue

        var h: CGFloat = 0
        var s: CGFloat = 0
        var v: CGFloat = 0

        // Calculate Hue
        if sub == 0 {
            // MAX = MIN(例・S = 0)のとき、 Hは定義されない。
            h = 0
        } else {
            if maxValue == r {
                h = (60 * (g - b) / sub) + 0
            } else if maxValue == g {
                h = (60 * (b - r) / sub) + 120
            } else if maxValue == b {
                h = (60 * (r - g) / sub) + 240
            }
            // さらに H += 360 if H < 0
            if h < 0 {
                h += 360
            }
        }

        // Calculate Saturation
        if maxValue > 0 {
            s = sub / maxValue
        }

        // Calculate Value
        v = maxValue

        return process(h / 360, s, v, a)
    }

}
