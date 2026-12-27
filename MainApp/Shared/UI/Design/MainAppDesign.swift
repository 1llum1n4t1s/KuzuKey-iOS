//
//  MainAppDesign.swift
//  azooKey
//
//  Created by ensan on 2023/03/14.
//  Copyright © 2023 ensan. All rights reserved.
//

import enum AzooKeyUtils.AzooKeySettingProvider
import CoreGraphics
import struct KeyboardViews.KeyboardLayoutContext
import enum KeyboardViews.KeyboardOrientation
import class UIKit.UIApplication
import class UIKit.UIDevice
import enum UIKit.UIDeviceOrientation
import class UIKit.UIWindowScene

enum MainAppDesign {
    static let imageMaximumWidth: Double = 500

    @MainActor static var keyboardOrientation: KeyboardOrientation {
        if UIDevice.current.userInterfaceIdiom == .phone {
            return .vertical
        }
        if let orientation = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })?
            .interfaceOrientation {
            if orientation.isPortrait {
                return .vertical
            }
            if orientation.isLandscape {
                return .horizontal
            }
        }
        switch UIDevice.current.orientation {
        case .landscapeLeft, .landscapeRight:
            return .horizontal
        case .portrait, .portraitUpsideDown, .faceUp, .faceDown, .unknown:
            return .vertical
        @unknown default:
            return .vertical
        }
    }

    /// キーボードを指定した向きで開いたときの画面の幅。
    @MainActor
    static func screenWidth(orientation: KeyboardOrientation) -> CGFloat? {
        guard let size = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first?.screen.bounds.size else {
            return nil
        }
        return switch orientation {
        case .vertical: min(size.width, size.height)
        case .horizontal: max(size.width, size.height)
        }
    }

    @MainActor
    static func keyboardLayoutContext(containerWidth: CGFloat, orientation: KeyboardOrientation? = nil) -> KeyboardLayoutContext {
        KeyboardLayoutContext(
            containerWidth: containerWidth,
            orientation: orientation ?? keyboardOrientation,
            idiom: .current,
            hasNumberRow: AzooKeySettingProvider.showsNumberRow
        )
    }
}
