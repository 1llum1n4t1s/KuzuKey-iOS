import AzooKeyUtils
import KeyboardViews
import SwiftUI

struct AppDataUpdateOverlay: View {
    @State private var messageManager = MessageManager()

    var body: some View {
        ForEach(messageManager.necessaryMessages, id: \.id) { data in
            if messageManager.requireShow(data.id) {
                switch data.id {
                case .mock, .ver3_0_zenzai_introduction:
                    EmptyView()
                case .ver1_9_user_dictionary_update, .iOS17_4_new_emoji, .iOS18_4_new_emoji, .iOS26_4_new_emoji:
                    DataUpdateView(id: data.id, manager: $messageManager) {
                        AdditionalDictManager().userDictUpdate()
                    }
                }
            }
        }
    }
}
