//
//  InKeyboardSearchBar.swift
//  azooKey
//
//  Created by β α on 2023/03/17.
//  Copyright © 2023 DevEn3. All rights reserved.
//

import SwiftUI
import SwiftUtils

struct InKeyboardSearchBar<Extension: ApplicationSpecificKeyboardViewExtension>: View {
    init(text: Binding<String>, configuration: Configuration, initiallyFocused: Bool = false) {
        self._text = text
        self.configuration = configuration
        self.initiallyFocused = initiallyFocused
    }
    struct Configuration {
        var placeholder: String?
        var clearButtonMode: UITextField.ViewMode?
        var theme: Extension.Theme?
    }

    private let configuration: Configuration
    private let initiallyFocused: Bool
    // 親の再評価で変わると、登録したproxyを解除できない
    @State private var id = UUID()
    @Binding private var text: String
    @State private var proxyWrapper = IKTextDocumentProxyWrapper()
    @Environment(\.userActionManager) private var action

    var body: some View {
        SearchBarWrapper(proxyWrapper: $proxyWrapper, text: $text, configuration: configuration, initiallyFocused: self.initiallyFocused)
            .onDisappear {
                action.setTextDocumentProxy(.ikTextFieldProxy(id, nil))
            }
            .onChange(of: proxyWrapper) { (_, newValue) in
                action.setTextDocumentProxy(.ikTextFieldProxy(id, newValue.proxy))
                if newValue.proxy != nil {
                    action.setTextDocumentProxy(.preference(.ikTextField))
                }
            }
    }
}

private struct SearchBarWrapper<Extension: ApplicationSpecificKeyboardViewExtension>: UIViewRepresentable {
    @Binding var proxyWrapper: IKTextDocumentProxyWrapper
    @Binding var text: String
    @Environment(\.userActionManager) private var action
    @Environment(VariableStates.self) private var variableStates
    var configuration: InKeyboardSearchBar<Extension>.Configuration
    var initiallyFocused: Bool

    func makeUIView(context: UIViewRepresentableContext<Self>) -> UISearchTextField {
        let view = UISearchTextField(frame: .zero)

        view.delegate = context.coordinator
        // MARK: `inputView`に空の`UIView`を入れないと、フォーカスが当たったタイミングで標準のキーボードを開こうとしてエラーになることがある。
        view.inputView = UIView()
        // inputDelegateの調整
        view.inputDelegate = context.coordinator

        if let placeholder = configuration.placeholder, let theme = configuration.theme {
            let weight: UIFont.Weight
            switch theme.textFont {
            case .ultraLight:
                weight = .ultraLight
            case .thin:
                weight = .thin
            case .light:
                weight = .light
            case .regular:
                weight = .regular
            case .medium:
                weight = .medium
            case .semibold:
                weight = .semibold
            case .bold:
                weight = .bold
            case .heavy:
                weight = .heavy
            case .black:
                weight = .black
            }
            let font = UIFont.systemFont(ofSize: 15, weight: weight)
            view.attributedPlaceholder = .init(string: placeholder, attributes: [
                .foregroundColor: UIColor(theme.resultTextColor.color.opacity(0.7)),
                .font: font,
            ])
            view.textColor = UIColor(theme.resultTextColor.color)
            view.rightView?.tintColor = UIColor(theme.resultTextColor.color)
            view.leftView?.tintColor = UIColor(theme.resultTextColor.color.opacity(0.7))
        } else {
            view.placeholder = configuration.placeholder
        }

        if let mode = configuration.clearButtonMode {
            view.clearButtonMode = mode
        }

        // 背景は、置く側で付ける
        view.borderStyle = .none
        view.backgroundColor = .clear

        // 検索欄の高さは決まっているので、虫眼鏡がはみ出さない大きさで止める
        view.maximumContentSizeCategory = .extraExtraExtraLarge
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.addTarget(context.coordinator, action: #selector(context.coordinator.textFieldDidChange), for: .editingChanged)
        if initiallyFocused {
            view.becomeFirstResponder()
        }
        proxyWrapper.proxy = IKTextDocumentProxy(input: view)
        return view
    }

    func updateUIView(_ view: UISearchTextField, context: UIViewRepresentableContext<Self>) {
        if view.text != text {
            Task {
                view.text = text
            }
        }
    }

    func makeCoordinator() -> Self.Coordinator {
        Coordinator(parent: self)
    }

    class Coordinator: NSObject, UITextFieldDelegate, UISearchTextFieldDelegate, UITextInputDelegate {
        @available(iOS 18.4, *)
        func conversationContext(_ context: UIConversationContext?, didChange textInput: (any UITextInput)?) {}

        var parent: SearchBarWrapper

        init(parent: SearchBarWrapper) {
            self.parent = parent
        }

        func textFieldDidBeginEditing(_ view: UITextField) {
            debug("textFieldDidBeginEditing")
            parent.text = view.text ?? ""
            // 登録は次の描画まで遅れるので、フォーカスが移ったことを先に伝える
            parent.action.setTextDocumentProxy(.preference(.ikTextField))
            parent.proxyWrapper.proxy = IKTextDocumentProxy(input: view)
        }

        func textFieldDidChangeSelection(_ view: UITextField) {
            parent.text = view.text ?? ""
        }

        @objc func textFieldDidChange(_ view: UITextField) {
            parent.text = view.text ?? ""
            parent.action.notifyKeyboardTextFieldDidEdit(variableStates: parent.variableStates)
        }

        func textFieldShouldClear(_ view: UITextField) -> Bool {
            // 未確定を残すと、次の入力が消えたはずの文字に続いてしまう
            parent.action.finishComposition()
            return true
        }

        func textFieldDidEndEditing(_ view: UITextField) {
            parent.text = view.text ?? ""
            parent.proxyWrapper.proxy = nil
        }

        func notifyWillChange(_ textInput: any UITextInput) {
            let proxy = IKTextDocumentProxy(input: textInput)
            self.parent.action.notifySomethingWillChange(
                left: proxy.documentContextBeforeInput ?? "",
                center: proxy.selectedText ?? "",
                right: proxy.documentContextAfterInput ?? ""
            )
        }

        func notifyDidChange(_ textInput: any UITextInput) {
            let proxy = IKTextDocumentProxy(input: textInput)
            self.parent.action.setTextDocumentProxy(.preference(.ikTextField))
            self.parent.action.notifySomethingDidChange(
                a_left: proxy.documentContextBeforeInput ?? "",
                a_center: proxy.selectedText ?? "",
                a_right: proxy.documentContextAfterInput ?? "",
                variableStates: self.parent.variableStates
            )
        }

        // MARK: こちらで`textWillChange`などをハンドルすることで、`KeyboardViewController`では扱われなくなる
        func selectionWillChange(_ textInput: (any UITextInput)?) {
            debug("TextViewWrapper.Coordinator.selectionWillChange")
            guard let textInput else {
                return
            }
            self.notifyWillChange(textInput)
        }

        func selectionDidChange(_ textInput: (any UITextInput)?) {
            debug("TextViewWrapper.Coordinator.selectionDidChange")
            guard let textInput else {
                return
            }
            self.notifyDidChange(textInput)
        }

        func textWillChange(_ textInput: (any UITextInput)?) {
            debug("TextViewWrapper.Coordinator.textWillChange")
            guard let textInput else {
                return
            }
            self.notifyWillChange(textInput)
        }

        func textDidChange(_ textInput: (any UITextInput)?) {
            debug("TextViewWrapper.Coordinator.textDidChange")
            guard let textInput else {
                return
            }
            self.notifyDidChange(textInput)
        }
    }
}
