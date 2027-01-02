@testable import AzooKeyUtils
@testable import KeyboardViews
import SwiftUI
import Testing
import UIKit

extension KeyboardSceneTests {
    @MainActor
    struct KeyboardViewRefreshTests {
        private struct CandidateMock: ResultViewItemData {
            let inputable = true
            let text: String
            var label: ResultViewItemLabelStyle { .text(text) }
            #if DEBUG
            func getDebugInformation() -> String { text }
            #endif
        }

        private final class Screen {
            let states: VariableStates
            private let window: UIWindow
            private let controller: UIViewController

            @MainActor init(tab: KeyboardTab.ExistentialTab, allowsLiquidGlass: Bool = false) {
                self.states = VariableStates(
                    interfaceWidth: 402,
                    orientation: .vertical,
                    clipboardHistoryManagerConfig: ClipboardHistoryManagerConfig(),
                    tabManagerConfig: TabManagerConfig(),
                    userDefaults: UserDefaults(suiteName: "KeyboardViewRefreshTests.\(UUID().uuidString)")!,
                    layoutIdiom: .phone
                )
                self.states.setTabForPreview(tab)
                self.controller = UIHostingController(
                    rootView: KeyboardView<AzooKeyKeyboardViewExtension>()
                        .environment(self.states)
                        .environment(\.showMessage, false)
                        .environment(\.allowsLiquidGlass, allowsLiquidGlass)
                        .themeEnvironment(AzooKeyTheme.base)
                )
                self.window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 400))
                self.window.rootViewController = self.controller
                self.window.isHidden = false
            }

            @MainActor func image() async throws -> Data {
                for _ in 0..<5 {
                    self.controller.view.setNeedsLayout()
                    self.controller.view.layoutIfNeeded()
                    try await Task.sleep(for: .milliseconds(100))
                }
                let image = UIGraphicsImageRenderer(bounds: self.window.bounds).image { self.window.layer.render(in: $0.cgContext) }
                return try #require(image.pngData())
            }

            @MainActor func close() {
                self.window.isHidden = true
            }
        }

        private func assertRefreshes(
            tab: KeyboardTab.ExistentialTab,
            prepare: (VariableStates) -> Void = { _ in },
            change: (VariableStates) -> Void,
            sourceLocation: SourceLocation = #_sourceLocation
        ) async throws {
            let screen = Screen(tab: tab)
            defer { screen.close() }
            prepare(screen.states)
            let before = try await screen.image()
            let unchanged = try await screen.image()
            #expect(before == unchanged, "変更していないのに表示が変わった", sourceLocation: sourceLocation)
            change(screen.states)
            let after = try await screen.image()
            #expect(before != after, "変更が表示に反映されていない", sourceLocation: sourceLocation)
        }

        @Test func shiftRefreshesKeys() async throws {
            try await assertRefreshes(tab: .qwerty_abc) { $0.boolStates.isShifted = true }
        }

        @Test func candidatesRefreshBar() async throws {
            try await assertRefreshes(tab: .flick_hira) {
                $0.setEnterKeyState(.complete)
                $0.resultModel.setResults([CandidateMock(text: "日本語")])
            }
        }

        @Test func tabChangeRefreshesKeys() async throws {
            try await assertRefreshes(tab: .flick_hira) { $0.setTab(.system(.qwerty_english)) }
        }

        @Test func inputModeSwitchKeyRefreshesKeys() async throws {
            let original = SemiStaticStates.shared.needsInputModeSwitchKey
            defer { SemiStaticStates.shared.setNeedsInputModeSwitchKey(original) }
            try await assertRefreshes(tab: .flick_hira) { _ in SemiStaticStates.shared.setNeedsInputModeSwitchKey(!original) }
        }

        @Test func liquidGlassChangeRefreshesKeysOnlyWhereSupported() async throws {
            let original = LiquidGlass.value
            defer { LiquidGlass.value = original }
            LiquidGlass.value = false
            let screen = Screen(tab: .flick_hira, allowsLiquidGlass: true)
            defer { screen.close() }
            let before = try await screen.image()
            LiquidGlass.value = true
            screen.states.settingsDidChange()
            let after = try await screen.image()
            #expect((before != after) == LiquidGlass.isSupported)
        }

        @Test func panelLampChangeRefreshesKeys() async throws {
            #expect(!ShowsFlickPanelLamps.defaultValue)
            let original = ShowsFlickPanelLamps.value
            defer { ShowsFlickPanelLamps.value = original }
            ShowsFlickPanelLamps.value = false
            try await assertRefreshes(tab: .flick_hira) {
                ShowsFlickPanelLamps.value = true
                $0.settingsDidChange()
            }
        }

        @Test func restorableCompositionRefreshesKeys() async throws {
            try await assertRefreshes(tab: .flick_hira) {
                $0.undoAction = .init(action: .restoreComposition, textChangedCount: $0.textChangedCount)
            }
        }

        @Test func settingsChangeRefreshesKeys() async throws {
            let original = UseFlickNextCandidateKey.value
            defer { UseFlickNextCandidateKey.value = original }
            try await assertRefreshes(tab: .flick_hira) {
                $0.resultModel.setResults([CandidateMock(text: "日本語")])
            } change: {
                UseFlickNextCandidateKey.value = !original
                $0.settingsDidChange()
            }
        }
    }
}
