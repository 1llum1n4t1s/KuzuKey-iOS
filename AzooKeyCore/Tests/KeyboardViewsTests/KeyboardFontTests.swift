import KeyboardThemes
@testable import KeyboardViews
import Testing

struct KeyboardFontTests {
    /// 保存した設定を読めなくならないように、値を変えないこと
    @Test func savedValuesStayTheSame() {
        #expect(KeyboardFont.allCases.map(\.rawValue) == [
            "system",
            "ibm-plex-sans-jp", "noto-sans-jp", "m-plus-2", "m-plus-rounded-1c", "murecho", "zen-kaku-gothic-new", "line-seed-jp",
            "udev-gothic-jpdoc", "plemoljp", "moralerspace-neon-jpdoc",
        ])
    }

    @Test(arguments: [
        (KeyboardFont.system, ThemeFontWeight.bold, nil),
        (.notoSansJP, .ultraLight, "NotoSansJP-VF"),
        (.notoSansJP, .black, "NotoSansJP-VF"),
        (.ibmPlexSansJP, .ultraLight, "IBMPlexSansJP-Regular"),
        (.ibmPlexSansJP, .regular, "IBMPlexSansJP-Regular"),
        (.ibmPlexSansJP, .medium, "IBMPlexSansJP-Medium"),
        (.ibmPlexSansJP, .semibold, "IBMPlexSansJP-Bold"),
        (.ibmPlexSansJP, .black, "IBMPlexSansJP-Bold"),
        (.lineSeedJP, .medium, "LINESeedJP-Regular"),
        (.lineSeedJP, .semibold, "LINESeedJP-Bold"),
    ] as [(KeyboardFont, ThemeFontWeight, String?)])
    func themeWeightSelectsClosestFile(font: KeyboardFont, weight: ThemeFontWeight, expected: String?) {
        #expect(font.fileName(for: weight) == expected)
    }

    /// 幅を測る書体が、表示する太さと違うと、太い着せ替えで文字がはみ出す
    @MainActor @Test func standardFontIsMeasuredWithTheWeightOfTheTheme() {
        #expect(KeyboardFont.system.measuringFont(size: 20, weight: .bold) == .systemFont(ofSize: 20, weight: .bold))
    }
}
