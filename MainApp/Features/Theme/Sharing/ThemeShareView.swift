//
//  ThemeShareView.swift
//  MainApp
//
//  Created by ensan on 2021/02/11.
//  Copyright © 2021 ensan. All rights reserved.
//

import AzooKeyUtils
import Foundation
import SwiftUI

final class ShareImage {
    private(set) var image: UIImage?

    func setImage(_ uiImage: UIImage?) {
        if let uiImage {
            self.image = uiImage
        }
    }
}

struct ThemeShareView: View {
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private let theme: AzooKeyTheme
    private let dismissProcess: () -> Void

    init(theme: AzooKeyTheme, shareImage: ShareImage, dismissProcess: @escaping () -> Void) {
        self.theme = theme
        self.dismissProcess = dismissProcess
        self.shareImage = shareImage
    }
    @State private var showActivityView: Bool = false
    @State private var previewContainerWidth: CGFloat = 0
    private var shareImage: ShareImage

    @MainActor @ViewBuilder private var keyboardPreview: some View {
        KeyboardPreview(theme: theme)
    }

    @MainActor @ViewBuilder private var captureKeyboardPreview: some View {
        let resolvedSize = KeyboardPreviewSizing.resolvedExtensionSize(
            fallbackWidth: previewContainerWidth,
            orientation: verticalSizeClass == .compact ? .horizontal : MainAppDesign.keyboardOrientation
        )
        KeyboardPreview(
            theme: theme,
            sizing: .render(
                resolvedSize: resolvedSize,
                scale: 0.9
            ),
            orientation: verticalSizeClass == .compact ? .horizontal : MainAppDesign.keyboardOrientation
        )
    }
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text("着せ替えが完成しました🎉")
                    .font(.title.bold())
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 24)

                Button {
                    let renderer = ImageRenderer(content: captureKeyboardPreview)
                    renderer.scale = 3.0
                    if let image = renderer.uiImage {
                        shareImage.setImage(image)
                    }
                    showActivityView = true
                } label: {
                    Label("シェアする", systemImage: "square.and.arrow.up")
                }
                .disabled(previewContainerWidth <= 0)
                .primaryLargeButtonStyle()
                .modifier(ActionWidth())
                keyboardPreview
                Button("閉じる") {
                    self.dismissProcess()
                }
                .buttonStyle(SecondaryLargeButtonStyle())
                .modifier(ActionWidth())
            }
            .padding(.vertical, 24)
        }
        // 収まるときは、これまでどおり中央に置く
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .sheet(isPresented: self.$showActivityView, content: {
            if let image = shareImage.image {
                ActivityView(
                    activityItems: [TextActivityItem(String(localized: "KuzuKeyで着せ替えました！"), hashtags: ["#KuzuKey"], links: ["https://github.com/1llum1n4t1s/KuzuKey-iOS"]), ImageActivityItem(image)],
                    applicationActivities: nil
                )
            }
        })
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            previewContainerWidth = width
        }
    }
}

struct ActivityView: UIViewControllerRepresentable {

    let activityItems: [Any]
    let applicationActivities: [UIActivity]?

    func makeUIViewController(context: UIViewControllerRepresentableContext<ActivityView>) -> UIActivityViewController {
        UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: applicationActivities
        )
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: UIViewControllerRepresentableContext<ActivityView>) {
        // Nothing to do
    }
}

final class TextActivityItem: NSObject, UIActivityItemSource {
    let text: String
    let hashtags: [String]
    let links: [String]

    init(_ text: String, hashtags: [String] = [], links: [String] = []) {
        self.text = text
        self.links = links
        self.hashtags = hashtags
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        NSObject()
    }

    func activityViewController(_ activityViewController: UIActivityViewController, itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        if activityType == .postToTwitter {
            return text + " " + hashtags.joined(separator: " ") + "\n" + links.joined(separator: "\n")
        }
        return text + "\n" + links.joined(separator: "\n")
    }
}

final class ImageActivityItem: NSObject, UIActivityItemSource {

    var image: UIImage?
    init(_ image: UIImage?) {
        self.image = image
    }

    // 実際に渡す
    func activityViewController(_ activityViewController: UIActivityViewController, itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        image
    }

    // 仮に渡す
    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        image ?? UIImage()
    }
}

private struct ActionWidth: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 24)
            .frame(maxWidth: MainAppDesign.imageMaximumWidth)
            .frame(maxWidth: .infinity)
    }
}
