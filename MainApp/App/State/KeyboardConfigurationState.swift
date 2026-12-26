import AzooKeyUtils
import KeyboardViews
import SwiftUI

@MainActor
final class KeyboardConfigurationState: ObservableObject {
    @Published var japaneseLayout: LanguageLayout
    @Published var englishLayout: LanguageLayout
    @Published private(set) var hasFullAccess = false

    init() {
        @KeyboardSetting(.japaneseKeyboardLayout) var japaneseKeyboardLayout
        @KeyboardSetting(.englishKeyboardLayout) var englishKeyboardLayout

        self.japaneseLayout = japaneseKeyboardLayout
        self.englishLayout = englishKeyboardLayout

        SemiStaticStates.shared.setHapticsAvailable()
        SemiStaticStates.shared.setScreenWidth(UIScreen.main.bounds.width)
    }

    /// フルアクセスは「設定」アプリで変わるので、アプリが前面に来るたびに読み直す。
    func reloadFullAccess() {
        SemiStaticStates.shared.setup()
        hasFullAccess = SemiStaticStates.shared.hasFullAccess
    }
}
