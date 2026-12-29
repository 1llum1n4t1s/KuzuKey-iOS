import SwiftUI

/// 記事の画面。題は一覧の行と同じ言葉にする。
struct TipsArticleView<Content: View>: View {
    private let article: TipsArticle
    private let content: Content

    init(_ article: TipsArticle, @ViewBuilder content: () -> Content) {
        self.article = article
        self.content = content()
    }

    var body: some View {
        Form {
            content
        }
        .navigationTitle(Text(article.title))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 手順の1つ。2つ以上あるときだけ番号を付ける。必要なら、押すキーの絵を下に添える。
struct TipsStep<Figure: View>: View {
    private let number: Int?
    private let text: LocalizedStringKey
    private let figure: Figure

    init(_ number: Int?, _ text: LocalizedStringKey, @ViewBuilder figure: () -> Figure = { EmptyView() }) {
        self.number = number
        self.text = text
        self.figure = figure()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if let number {
                Image(systemName: "\(number).circle.fill")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text(verbatim: "\(number)"))
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(text)
                    .fixedSize(horizontal: false, vertical: true)
                figure
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// 押すキーと、その指の動き。画面の写真と違い、キーボードの見た目が変わっても古くならない。
struct TipsKeyFigure: View {
    enum KeyLabel {
        case text(String)
        case image(String)
    }

    enum Gesture {
        case press, longPress, doublePress, flickLeft, flickUp, flickRight, flickDown

        var name: LocalizedStringKey {
            switch self {
            case .press: "押す"
            case .longPress: "長押し"
            case .doublePress: "続けて2回押す"
            case .flickLeft: "左へフリック"
            case .flickUp: "上へフリック"
            case .flickRight: "右へフリック"
            case .flickDown: "下へフリック"
            }
        }

        var systemImage: String {
            switch self {
            case .press, .doublePress: "hand.tap"
            case .longPress: "hand.tap.fill"
            case .flickLeft: "arrow.left"
            case .flickUp: "arrow.up"
            case .flickRight: "arrow.right"
            case .flickDown: "arrow.down"
            }
        }
    }

    private let key: KeyLabel
    private let gesture: Gesture

    init(_ key: KeyLabel, _ gesture: Gesture) {
        self.key = key
        self.gesture = gesture
    }

    var body: some View {
        HStack(spacing: 12) {
            Group {
                switch key {
                case let .text(text): Text(verbatim: text)
                case let .image(name): Image(systemName: name)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minWidth: 56, minHeight: 44)
            .background(Color(.secondarySystemFill), in: .rect(cornerRadius: 8))
            Label(gesture.name, systemImage: gesture.systemImage)
                .labelStyle(.titleAndIcon)
                .font(.subheadline.weight(.semibold))
        }
    }
}
