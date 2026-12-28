import StoreKit
import SwiftUI

private struct ReviewRequestModifier: ViewModifier {
    @Environment(\.requestReview) private var requestReview
    @Environment(RequestReviewManager.self) private var reviewPrompt

    func body(content: Content) -> some View {
        content.onAppear {
            if reviewPrompt.shouldTryRequestReview, reviewPrompt.shouldRequestReview() {
                requestReview()
            }
        }
    }
}

extension View {
    /// 辞書や着せ替えを編集して戻ってきたときに、レビューを依頼するかを決める。
    func requestsReviewOnReturn() -> some View {
        modifier(ReviewRequestModifier())
    }
}
