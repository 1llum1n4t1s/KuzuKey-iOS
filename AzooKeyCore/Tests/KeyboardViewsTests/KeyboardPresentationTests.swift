@testable import KeyboardViews
import Testing
import UIKit

struct KeyboardPresentationTests {
    @Test func scenePortraitWinsEvenWhenAnInputWindowIsWiderThanItIsTall() {
        let presentation = KeyboardPresentation(sceneSize: CGSize(width: 466, height: 270), interfaceOrientation: .portrait)
        #expect(presentation.orientation == .vertical)
    }

    @Test func unknownSceneOrientationUsesSceneDimensionsOrTheLastKnownOrientation() {
        #expect(KeyboardPresentation(sceneSize: CGSize(width: 466, height: 678), interfaceOrientation: .unknown).orientation == .vertical)
        let unattached = KeyboardPresentation(sceneSize: .zero, interfaceOrientation: .unknown, fallbackOrientation: .horizontal)
        #expect(unattached.orientation == .horizontal)
    }

}
