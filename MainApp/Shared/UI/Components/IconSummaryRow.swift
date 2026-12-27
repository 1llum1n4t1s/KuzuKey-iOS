import SwiftUI

/// アイコン、名前、中身の一行説明、今の値。一覧から画面へ移る行に使う。
struct IconSummaryRow<Value: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let title: LocalizedStringResource
    private let summary: LocalizedStringResource
    private let systemImage: String
    private let value: Value

    init(
        title: LocalizedStringResource,
        summary: LocalizedStringResource,
        systemImage: String,
        @ViewBuilder value: () -> Value
    ) {
        self.title = title
        self.summary = summary
        self.systemImage = systemImage
        self.value = value()
    }

    var body: some View {
        Group {
            // 文字が大きいときは横に並べると名前と説明が細切れになるので、縦に積む
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    icon
                    texts
                    stackedValue
                }
            } else if dynamicTypeSize >= .xxLarge {
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        texts
                        stackedValue
                    }
                } icon: {
                    icon
                }
            } else {
                LabeledContent {
                    value
                } label: {
                    Label {
                        texts
                    } icon: {
                        icon
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var icon: some View {
        Image(systemName: systemImage)
            .foregroundStyle(.tint)
            .accessibilityHidden(true)
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(summary)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var stackedValue: some View {
        value
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }
}
