import AzooKeyUtils
import KeyboardViews
import SwiftUI

@MainActor
@Observable
final class KeyboardConfigurationState {
    var japaneseLayout: LanguageLayout
    var englishLayout: LanguageLayout
    private(set) var hasFullAccess = false

    init() {
        @KeyboardSetting(.japaneseKeyboardLayout) var japaneseKeyboardLayout
        @KeyboardSetting(.englishKeyboardLayout) var englishKeyboardLayout

        self.japaneseLayout = japaneseKeyboardLayout
        self.englishLayout = englishKeyboardLayout

        SemiStaticStates.shared.setHapticsAvailable()
        SemiStaticStates.shared.setScreenWidth(UIScreen.main.bounds.width)
    }

    /// 入力方法はキーボードの中でも変わるので、アプリが前面に来るたびに読み直す。
    func reloadLayouts() {
        japaneseLayout = JapaneseKeyboardLayout.value
        englishLayout = EnglishKeyboardLayout.value
    }

    /// フルアクセスは「設定」アプリで変わるので、アプリが前面に来るたびに読み直す。
    func reloadFullAccess() {
        SemiStaticStates.shared.setup()
        hasFullAccess = SemiStaticStates.shared.hasFullAccess
    }
}
