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

    /// 日本語か英語で使うことがある入力方法かどうか。
    /// フルアクセスがオフだと、キーボードの中で選んだ入力方法をアプリから読めないので、どちらも使うものとして扱う。
    func mayUse(_ layout: LanguageLayout) -> Bool {
        !hasFullAccess || japaneseLayout == layout || englishLayout == layout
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
