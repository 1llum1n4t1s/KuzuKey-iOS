import SwiftUI

public struct HelpAlertButton: View {
    public init(title: LocalizedStringResource, explanation: LocalizedStringResource) {
        self.title = title
        self.explanation = explanation
    }
    private var title: LocalizedStringResource
    private var explanation: LocalizedStringResource

    @State private var showAlert = false
    public var body: some View {
        Button {
            showAlert = true
        } label: {
            Image(systemName: "questionmark.circle")
        }
        .alert(Text(title), isPresented: $showAlert) {
            Button("OK") {
                self.showAlert = false
            }
        } message: {
            Text(explanation)
        }
    }
}
