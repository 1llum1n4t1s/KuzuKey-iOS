import SwiftUI

enum CandidateCharacterWidth {
    case half
    case full

    init?(_ text: String) {
        var hasHalf = false
        var hasFull = false
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x21 ... 0x7E, 0xA5, 0xFF61 ... 0xFF9F: hasHalf = true
            case 0x3000, 0xFF01 ... 0xFF5E, 0xFFE5: hasFull = true
            default: break
            }
        }
        guard hasHalf != hasFull else {
            return nil
        }
        self = hasFull ? .full : .half
    }

    @MainActor static func needsMarks(in results: [ResultData]) -> Bool {
        var hasHalf = false
        var hasFull = false
        var hasHalfKana = false
        var hasFullKana = false
        for result in results {
            guard case let .text(text) = result.candidate.label else {
                continue
            }
            switch Self(text) {
            case .half: hasHalf = true
            case .full: hasFull = true
            case nil: break
            }
            for scalar in text.unicodeScalars {
                switch scalar.value {
                case 0xFF66 ... 0xFF9D: hasHalfKana = true
                case 0x30A1 ... 0x30FA: hasFullKana = true
                default: break
                }
            }
            if hasHalf && hasFull || hasHalfKana && hasFullKana {
                return true
            }
        }
        return false
    }

    var mark: String {
        self == .half ? "半" : "全"
    }

    var name: LocalizedStringKey {
        self == .half ? "半角" : "全角"
    }
}

struct CandidateText: View {
    static let markWidth: CGFloat = 12

    let text: String
    let font: KeyboardTextFont
    let showsWidth: Bool

    private var label: some View {
        Text(Design.fonts.forceJapaneseFont(text: text))
            .keyboardFont(font)
    }

    var body: some View {
        if showsWidth, let width = CandidateCharacterWidth(text) {
            HStack(alignment: .top, spacing: 2) {
                label
                Text(verbatim: width.mark)
                    .font(.system(size: 9))
                    .fixedSize()
                    .opacity(0.7)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityValue(Text(width.name))
        } else {
            label
        }
    }
}
