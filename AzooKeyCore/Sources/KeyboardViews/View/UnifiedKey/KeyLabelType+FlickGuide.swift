import CustardKit

extension KeyLabelType {
    func withFlickGuide(_ flickMap: [FlickDirection: UnifiedVariation]) -> Self {
        let main: String? = switch self {
        case let .text(text): text.first.map(String.init)
        case let .symbols(symbols): symbols.first
        case .mainAndDirections, .image, .customImage, .changeKeyboard, .kuzuKeyMark: nil
        }
        func text(_ direction: FlickDirection) -> String? {
            guard case let .text(text) = flickMap[direction]?.label, !text.isEmpty else {
                return nil
            }
            return text
        }
        guard let main, !flickMap.isEmpty else {
            return self
        }
        return .mainAndDirections(main, .init(left: text(.left), top: text(.top), right: text(.right), bottom: text(.bottom)))
    }
}
