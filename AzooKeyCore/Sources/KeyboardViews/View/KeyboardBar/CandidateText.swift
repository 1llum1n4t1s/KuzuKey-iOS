import SwiftUI

/// 候補に含まれる英数字・記号・カナの幅
enum CandidateCharacterWidth {
    case half
    case full

    /// 全角と半角の別がある文字を含まないか、両方が混ざっているときは`nil`。
    init?(_ text: String) {
        var hasHalf = false
        var hasFull = false
        for scalar in text.unicodeScalars {
            switch scalar.value {
            // 半角の空白は英文の区切りにも入るので、半角の候補の手がかりにしない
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

    /// 全角と半角の候補が並んでいて、見分ける印が要るかどうか
    @MainActor static func needsMarks(in results: [ResultData]) -> Bool {
        var hasHalf = false
        var hasFull = false
        // カタカナはふつう全角なので全角の印は付けないが、半角のカナと並ぶときは見分ける印が要る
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

    /// 日本語の字を1文字で示す印なので、ほかの言語でも訳さない。読み上げには`name`を使う。
    var mark: String {
        self == .half ? "半" : "全"
    }

    var name: LocalizedStringKey {
        self == .half ? "半角" : "全角"
    }
}

/// 変換候補の文字。全角と半角の候補が並ぶときは、右上に「全」「半」を添える。
struct CandidateText: View {
    /// 印とすき間のために空ける幅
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
