//
//  KeyboardViewController.swift
//  Keyboard
//
//  Created by ensan on 2020/04/06.
//  Copyright © 2020 ensan. All rights reserved.
//

import AzooKeyUtils
import Contacts
import KanaKanjiConverterModule
import KeyboardExtensionUtils
import KeyboardViews
import SwiftUI
import SwiftUtils
import UIKit

final private class KeyboardHostingController<Content: View>: UIHostingController<Content> {
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge {
        .bottom
    }
}

extension UIInputView: @retroactive UIInputViewAudioFeedback {
    open var enableInputClicksWhenVisible: Bool {
        true
    }
}

extension UIKeyboardType: @retroactive CustomDebugStringConvertible {
    public var debugDescription: String {
        switch self {
        case .URL: return ".URL"
        case .asciiCapable: return ".asciiCapable"
        case .asciiCapableNumberPad: return ".asciiCapableNumberPad"
        case .decimalPad: return ".decimalPad"
        case .default: return ".default"
        case .emailAddress: return ".emailAddress"
        case .namePhonePad: return ".namePhonePad"
        case .numberPad: return ".numberPad"
        case .numbersAndPunctuation: return ".numbersAndPunctuation"
        case .phonePad: return ".phonePad"
        case .twitter: return ".twitter"
        case .webSearch: return ".webSearch"
        @unknown default:
            return "unknown value: \(self.rawValue)"
        }
    }
}

/// 連絡先の氏名から変換の辞書を作る。読み出せないときは空を返す
private func loadContactDictionary() -> [DicdataElement] {
    let names: Set<ImportedWord>
    do {
        names = try ContactNames.load()
    } catch {
        debug("連絡先を読み込めません", error)
        return []
    }
    return names.map { item in
        let (cid, mid, value): (Int, Int, PValue) = switch item.kind {
        case .surname: (CIDData.人名姓.cid, MIDData.人名姓.mid, -6)
        case .middleName: (CIDData.人名一般.cid, MIDData.一般.mid, -6)
        case .givenName: (CIDData.人名名.cid, MIDData.人名名.mid, -6)
        case .fullName: (CIDData.人名一般.cid, MIDData.一般.mid, -10)
        case .organization: (CIDData.固有名詞組織.cid, MIDData.組織.mid, -7)
        case .systemDictionary: (CIDData.固有名詞.cid, MIDData.一般.mid, -6)
        }
        // 変換器はカタカナの読みで照合する
        return DicdataElement(word: item.word, ruby: item.reading.toKatakana(), cid: cid, mid: mid, value: value)
    }
}

final class KeyboardViewController: UIInputViewController {
    private static var keyboardViewHost: KeyboardHostingController<Keyboard>?
    private static var loadedInstanceCount: Int = 0
    /// 表示してから、閉じる処理をまだ行っていない
    private static var needsClosing = false
    private static var topMarginTracker = SystemTopMarginTracker<ObjectIdentifier>()
    private static let hostObservers: [any NSObjectProtocol] = [
        observeHost(.NSExtensionHostWillResignActive) { topMarginTracker.resignActive(host: $0) },
        observeHost(.NSExtensionHostDidBecomeActive) { topMarginTracker.becomeActive(host: $0) },
    ]
    private static let action = KeyboardActionManager()
    private static let variableStates = VariableStates(
        clipboardHistoryManagerConfig: ClipboardHistoryManagerConfig(),
        tabManagerConfig: TabManagerConfig(),
        userDefaults: UserDefaults.standard,
        sharedUserDefaults: SharedStore.userDefaults
    )

    struct Keyboard: View {
        var theme: AzooKeyTheme
        var body: some View {
            KeyboardView<AzooKeyKeyboardViewExtension>()
                .themeEnvironment(theme)
                .environment(\.userActionManager, KeyboardViewController.action)
                .environment(KeyboardViewController.variableStates)
        }
    }

    private var keyboardHeightConstraint: NSLayoutConstraint?
    private var hostViewLeadingConstraint: NSLayoutConstraint?
    private var hostViewWidthConstraint: NSLayoutConstraint?
    private var hostViewHeightConstraint: NSLayoutConstraint?
    private var hostViewBottomConstraint: NSLayoutConstraint?
    /// 値の監視で最後に求めた高さ
    private var lastObservedHeight: CGFloat?
    private var lastSharedKeyboardSize: (size: CGSize, orientation: KeyboardOrientation)?
    private var lastKnownContainerSize: CGSize = .zero

    private var lastKnownSafeAreaInsets: UIEdgeInsets = .zero
    private var lastKnownOrientation: KeyboardOrientation?
    private var lastKnownReservedFrames: [CGRect] = []
    private var dictionaryImportTask: Task<Void, Never>?
    private var lastDocumentIdentifier: UUID?
    private var hostReturnKeyType: UIReturnKeyType = .default

    private var keyboardPresentation: KeyboardPresentation {
        guard let scene = view.window?.windowScene else {
            return KeyboardPresentation(sceneSize: .zero, interfaceOrientation: .unknown,
                                        fallbackOrientation: Self.variableStates.keyboardOrientation)
        }
        let geometry = scene.effectiveGeometry
        let size: CGSize
        if #available(iOS 26, *) {
            size = geometry.coordinateSpace.bounds.size
        } else {
            size = scene.coordinateSpace.bounds.size
        }
        return KeyboardPresentation(sceneSize: size, interfaceOrientation: geometry.interfaceOrientation,
                                    fallbackOrientation: Self.variableStates.keyboardOrientation)
    }

    private func currentKeyboardOrientation() -> KeyboardOrientation {
        keyboardPresentation.orientation
    }

    private func currentReservedFrames() -> [CGRect] {
        #if compiler(>=6.4) && canImport(SwiftUI, _version: 8.0.85.29)
        if #available(iOS 27.1, *) {
            return view.reservedRegions(kind: .division).map(\.frame)
                + view.reservedRegions(kind: .occlusion).map(\.frame)
        }
        #endif
        return []
    }

    private func currentKeyboardViewSize() -> CGSize {
        let viewSize = self.view.bounds.size
        if viewSize != .zero {
            return viewSize
        }
        if let superviewSize = self.view.superview?.bounds.size, superviewSize != .zero {
            return superviewSize
        }
        return self.rootParentViewController.view.bounds.size
    }

    private func applySizeUpdate(size: CGSize, orientation overrideOrientation: KeyboardOrientation? = nil, shouldUpdateHeight: Bool = false) {
        guard size.width > 0 else {
            return
        }
        let baseOrientation = overrideOrientation ?? currentKeyboardOrientation()
        let orientation: KeyboardOrientation
        if UIDevice.current.userInterfaceIdiom == .pad, size.width < 400 {
            orientation = .vertical
        } else {
            orientation = baseOrientation
        }
        SemiStaticStates.shared.setScreenWidth(size.width)
        KeyboardViewController.variableStates.setContainerWidth(
            size.width, orientation: orientation
        )
        if shouldUpdateHeight {
            self.updateScreenHeight()
        }
    }

    override func loadView() {
        super.loadView()
        // これをやることで背景が透け透けになり、OSネイティブに近い表示になる
        self.view.backgroundColor = .clear
    }

    override func viewDidLoad() {
        debug(#function, "loadedInstanceCount:", KeyboardViewController.loadedInstanceCount)
        super.viewDidLoad()
        SemiStaticStates.shared.setup()
        // 変換の管理が設定を読み始める前に呼ぶ
        SharedStore.useKeyboardLocalSettings()
        KeyboardViewController.loadedInstanceCount += 1
        _ = KeyboardViewController.hostObservers
        // 初期化の順序としてこの位置に置くこと
        KeyboardViewController.variableStates.initialize()

        self.setupInitialKeyboardHeight()

        DispatchQueue.main.async { [weak self] in
            self?.observeKeyboardHeight()
        }
    }

    /// 高さを決める値が変わるたびに、キーボードの高さの制約を更新する
    private func observeKeyboardHeight() {
        // 画面の配置まで監視の中で行うと、無関係な値の変化でも呼ばれるので、計算だけを監視する
        let height = withObservationTracking {
            self.resolveKeyboardHeight()
        } onChange: { [weak self] in
            // 値が変わる直前に呼ばれるので、新しい値は次の処理の順番で読む
            Task { @MainActor [weak self] in
                self?.observeKeyboardHeight()
            }
        }
        // Shiftの状態などが変わっただけでも呼ばれるので、高さが変わったときだけ画面へ反映する
        if self.lastObservedHeight != height {
            self.lastObservedHeight = height
            self.setKeyboardHeight(to: height)
        }
    }

    /// 今の状態に合うキーボード全体の高さを求め、本体アプリのプレビュー用に大きさを共有する
    private func resolveKeyboardHeight() -> CGFloat {
        let states = KeyboardViewController.variableStates
        let size = CGSize(
            width: states.containerWidth,
            // 本体アプリで数字の段の設定を変えてもプレビューが合うように、段が無いときの高さを渡す
            height: Design.heightRemovingNumberRow(states.interfaceSize.height + states.interfaceBottomOffset, context: states.layoutContext)
                + Design.keyboardScreenBottomPadding(context: states.layoutContext)
        )
        let orientation = states.keyboardOrientation
        if self.lastSharedKeyboardSize.map({ $0 != (size, orientation) }) ?? true {
            self.lastSharedKeyboardSize = (size, orientation)
            SharedStore.setResolvedKeyboardSize(size, orientation: orientation)
        }
        return self.keyboardHeight(with: states.upsideComponent)
    }

    /// 上に出す部品を`component`としたときの、キーボード全体の高さ
    private func keyboardHeight(with component: UpsideComponent?) -> CGFloat {
        let states = KeyboardViewController.variableStates
        let componentHeight = component.map {
            Design.upsideComponentHeight($0, context: states.layoutContext)
        } ?? 0
        let bodyHeight = if states.boolStates["isTextMagnifying"] ?? false {
            max(self.currentBodyHeight, Design.keyboardHeight(context: states.layoutContext))
        } else {
            self.currentBodyHeight
        }
        return bodyHeight + componentHeight + Design.keyboardScreenBottomPadding(context: states.layoutContext)
    }

    private var currentBodyHeight: CGFloat {
        let states = KeyboardViewController.variableStates
        // リサイズ中は、変化するmaximumHeightを使う
        return states.resizingState == .resizing
            ? states.maximumHeight
            : states.interfaceSize.height + states.interfaceBottomOffset
    }

    private func setupKeyboardView() {
        let theme = self.getCurrentTheme()
        let host = KeyboardViewController.keyboardViewHost ?? KeyboardHostingController(rootView: Keyboard(theme: theme))
        host.rootView.theme = theme

        // コントロールセンターを出しにくくする。
        host.setNeedsUpdateOfScreenEdgesDeferringSystemGestures()

        host.view.translatesAutoresizingMaskIntoConstraints = false
        self.view.translatesAutoresizingMaskIntoConstraints = true
        // 背景をOSネイティブにするのに必要
        host.view.backgroundColor = .clear

        self.addChild(host)
        self.view.addSubview(host.view)
        host.didMove(toParent: self)

        // 初期値に対してはゼロを指定しておく
        self.keyboardHeightConstraint = self.keyboardHeightConstraint ?? self.view.heightAnchor.constraint(equalToConstant: 0)
        self.keyboardHeightConstraint?.isActive = false

        self.hostViewLeadingConstraint = self.hostViewLeadingConstraint ?? host.view.leadingAnchor.constraint(equalTo: self.view.leadingAnchor)
        self.hostViewWidthConstraint = self.hostViewWidthConstraint ?? host.view.widthAnchor.constraint(equalTo: self.view.widthAnchor)
        self.hostViewHeightConstraint = self.hostViewHeightConstraint ?? host.view.heightAnchor.constraint(equalTo: self.view.heightAnchor)
        self.hostViewBottomConstraint = self.hostViewBottomConstraint ?? host.view.bottomAnchor.constraint(equalTo: self.view.bottomAnchor)
        NSLayoutConstraint.activate([
            self.hostViewLeadingConstraint!, self.hostViewWidthConstraint!, self.hostViewHeightConstraint!, self.hostViewBottomConstraint!
        ])
        KeyboardViewController.keyboardViewHost = host
        KeyboardViewController.action.setDelegateViewController(self)
        KeyboardViewController.action.setResultViewUpdateCallback(Self.variableStates)
    }

    /// キーボードの中で設定が変わったときに呼ぶ
    func reloadSettings() {
        KeyboardViewController.variableStates.settingsDidChange()
        self.reloadTheme()
    }

    private func reloadTheme() {
        KeyboardViewController.keyboardViewHost?.rootView.theme = self.getCurrentTheme()
    }

    private func getCurrentTheme() -> AzooKeyTheme {
        let indexManager = ThemeIndexManager.load()
        let defaultTheme = AzooKeySpecificTheme.default
        switch traitCollection.userInterfaceStyle {
        case .unspecified, .light:
            return (try? indexManager.theme(at: indexManager.selectedIndex)) ?? defaultTheme
        case .dark:
            return (try? indexManager.theme(at: indexManager.selectedIndexInDarkMode)) ?? defaultTheme
        @unknown default:
            return (try? indexManager.theme(at: indexManager.selectedIndex)) ?? defaultTheme
        }
    }

    private func setupInitialKeyboardHeight() {
        @KeyboardSetting(.keyboardHeightScale) var keyboardHeightScale: Double

        KeyboardViewController.variableStates.heightScaleFromKeyboardHeightSetting = keyboardHeightScale
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // 入力先のアプリが終了すると閉じる通知が届かないので、前の入力やパネルが残っていれば先に片付ける
        if KeyboardViewController.needsClosing {
            KeyboardViewController.closeSharedKeyboard()
        }
        KeyboardViewController.needsClosing = true
        if let extensionContext {
            KeyboardViewController.topMarginTracker.appear(host: ObjectIdentifier(extensionContext))
            KeyboardViewController.variableStates.hasSystemTopMargin = KeyboardViewController.topMarginTracker.hasMargin
        }
        if #available(iOS 26, *) {
            let size = self.currentKeyboardViewSize()
            self.applySizeUpdate(size: size)
        } else {
            let size = self.rootParentViewController.view.bounds.size
            SemiStaticStates.shared.setScreenWidth(size.width)
            KeyboardViewController.variableStates.setContainerWidth(
                size.width,
                orientation: UIScreen.main.bounds.width < UIScreen.main.bounds.height ? .vertical : .horizontal
            )
        }
        // 前に表示してから、本体アプリで設定が変わっていることがある
        KeyboardViewController.variableStates.settingsDidChange()
        // キーボードのセットアップはこの段階で行う
        self.setupKeyboardView()
        // 入力の設定も読み直す。proxyを今の画面のものへ替えたあとに呼ぶ
        KeyboardViewController.action.reloadInputSettings()
        // 大きさが前に表示したときと同じだと変化が通知されないので、ここで高さを設定する
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.setKeyboardHeight(to: self.resolveKeyboardHeight())
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        self.updateStates()

        // iOS 26より前は、元のFloating Keyboardの処理を使っています。
        if #available(iOS 26, *) {
            let size = self.currentKeyboardViewSize()
            self.applySizeUpdate(size: size, shouldUpdateHeight: true)
            debug(#function, size)
        } else {
            let size = self.rootParentViewController.view.bounds.size
            if size.width < SemiStaticStates.shared.screenWidth {
                SemiStaticStates.shared.setScreenWidth(size.width)
                KeyboardViewController.variableStates.setContainerWidth(
                    size.width,
                    orientation: UIScreen.main.bounds.size.width < UIScreen.main.bounds.size.height ? .vertical : .horizontal
                )
                self.updateScreenHeight()
                debug(#function, size)
            }
        }

        // 画面端の認識器がタッチの開始を遅らせないようにする
        for recognizer in self.view.window?.gestureRecognizers?.prefix(2) ?? [] {
            recognizer.delaysTouchesBegan = false
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard #available(iOS 26, *) else {
            return
        }
        let size = self.currentKeyboardViewSize()
        let orientation = currentKeyboardOrientation()
        let reservedFrames = currentReservedFrames()
        guard size != .zero,
              size != lastKnownContainerSize || orientation != lastKnownOrientation
                || view.safeAreaInsets != lastKnownSafeAreaInsets || reservedFrames != lastKnownReservedFrames else {
            return
        }
        lastKnownContainerSize = size
        lastKnownOrientation = orientation
        lastKnownSafeAreaInsets = view.safeAreaInsets
        lastKnownReservedFrames = reservedFrames
        self.applySizeUpdate(size: size, orientation: orientation, shouldUpdateHeight: true)
    }

    func updateStates() {
        // キーボードタイプはviewDidAppearのタイミングで取得できる
        KeyboardViewController.variableStates.setKeyboardType(self.textDocumentProxy.keyboardType)
        KeyboardViewController.variableStates.setTextContentType(self.textDocumentProxy.textContentType)

        // クリップボード履歴を更新する
        KeyboardViewController.variableStates.clipboardHistoryManager.reload()
        KeyboardViewController.variableStates.clipboardHistoryManager.checkUpdate()
        // ロード済みのインスタンスの数が増えすぎるとパフォーマンスに悪影響があるので、適当なところで強制終了する
        // viewDidAppearで強制終了すると再ロードが自然な形で実行される
        if KeyboardViewController.loadedInstanceCount > 15 {
            fatalError("Too many instance of KeyboardViewController was created")
        }

        SemiStaticStates.shared.setNeedsInputModeSwitchKey(self.needsInputModeSwitchKey)
        SemiStaticStates.shared.setHapticsAvailable()
        SemiStaticStates.shared.setHasFullAccess(self.hasFullAccess)
        SharedStore.shareKeyboardLocalSettings()

        self.dictionaryImportTask?.cancel()
        self.dictionaryImportTask = Task { [weak self] in
            guard let self else { return }
            @KeyboardSetting(.useOSUserDict) var useOSUserDict
            @KeyboardSetting(.syncsSystemDictionary) var syncsSystemDictionary
            var dict: [DicdataElement] = []
            if useOSUserDict || (syncsSystemDictionary && self.hasFullAccess) {
                let lexicon = await self.requestSupplementaryLexicon()
                if useOSUserDict {
                    dict = lexicon.entries.map {entry in DicdataElement(word: entry.documentText, ruby: entry.userInput.toKatakana(), cid: CIDData.固有名詞.cid, mid: MIDData.一般.mid, value: -6)}
                }
                if syncsSystemDictionary, self.hasFullAccess {
                    let words = Set(lexicon.entries.map { ImportedWord(reading: $0.userInput, word: $0.documentText, kind: .systemDictionary) })
                    Task.detached(priority: .utility) {
                        SystemLexiconFile.save(words)
                    }
                }
            }
            @KeyboardSetting(.enableContactImport) var enableContactImport
            if enableContactImport && self.hasFullAccess && CNContactStore.authorizationStatus(for: .contacts) == .authorized {
                // 連絡先が多いと時間がかかるので、列挙はメイン以外で行う
                dict += await Task.detached(priority: .utility) {
                    loadContactDictionary()
                }.value
            }
            // キーボードを閉じたあとの結果は反映しない
            guard !Task.isCancelled else { return }
            KeyboardViewController.action.importDynamicUserDictionary(dict)
        }
    }

    func updateResultView(_ candidates: [any ResultViewItemData]) {
        KeyboardViewController.variableStates.resultModel.setResults(candidates)
    }

    func makeChangeKeyboardButtonView<Extension: ApplicationSpecificKeyboardViewExtension>(size: CGFloat) -> ChangeKeyboardButtonView<Extension> {
        let selector = #selector(self.handleInputModeList(from:with:))
        return ChangeKeyboardButtonView(selector: selector, size: size)
    }

    override func viewWillDisappear(_ animated: Bool) {
        debug("KeyboardViewController.viewWillDisappear: キーボードが閉じられます")
        self.dictionaryImportTask?.cancel()
        KeyboardViewController.closeSharedKeyboard()
        KeyboardViewController.loadedInstanceCount -= 1
        super.viewWillDisappear(animated)
    }

    /// 通知の`object`は、表示のたびに変わる`extensionContext`
    private static func observeHost(
        _ name: Notification.Name,
        update: @escaping @MainActor @Sendable (ObjectIdentifier) -> Void
    ) -> any NSObjectProtocol {
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { notification in
            guard let host = notification.object.map({ ObjectIdentifier($0 as AnyObject) }) else {
                return
            }
            MainActor.assumeIsolated {
                update(host)
                variableStates.hasSystemTopMargin = topMarginTracker.hasMargin
            }
        }
    }

    private static func closeSharedKeyboard() {
        action.closeKeyboard()
        variableStates.closeKeyboard()
        needsClosing = false
    }

    override func viewWillTransition(to size: CGSize, with coordinator: any UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        if #available(iOS 26, *) {
            coordinator.animate(alongsideTransition: nil) { [weak self] _ in
                guard let self else {
                    return
                }
                let updatedSize = self.currentKeyboardViewSize()
                self.applySizeUpdate(size: updatedSize, shouldUpdateHeight: true)
            }
            return
        }
        SemiStaticStates.shared.setScreenWidth(size.width)
        if UIDevice.current.userInterfaceIdiom == .phone {
            KeyboardViewController.variableStates.setContainerWidth(
                size.width,
                orientation: UIScreen.main.bounds.width < UIScreen.main.bounds.height ? .vertical : .horizontal
            )
        } else {
            KeyboardViewController.variableStates.setContainerWidth(
                size.width,
                orientation: UIScreen.main.bounds.width < UIScreen.main.bounds.height ? .horizontal : .vertical
            )
        }
        self.updateScreenHeight()
    }

    var rootParentViewController: UIViewController {
        var viewController: UIViewController = self
        while let p = viewController.parent {
            viewController = p
        }
        return viewController
    }

    func prepareScreenHeight(for component: UpsideComponent?) {
        let variableStates = KeyboardViewController.variableStates
        variableStates.maximumHeight = max(variableStates.maximumHeight, self.currentBodyHeight)
        let totalHeight = self.keyboardHeight(with: component)
        debug(#function, "keyboardHeight prepared as", totalHeight)
        setKeyboardHeight(to: totalHeight)
    }

    func updateScreenHeight() {
        let component = KeyboardViewController.variableStates.upsideComponent
        prepareScreenHeight(for: component)
    }

    private func setKeyboardHeight(to height: CGFloat) {
        self.keyboardHeightConstraint?.isActive = true
        self.keyboardHeightConstraint?.constant = height
        if self.view.window != nil {
            UIView.performWithoutAnimation {
                self.view.layoutIfNeeded()
                self.view.superview?.layoutIfNeeded()
            }
        } else {
            self.view.setNeedsLayout()
            self.view.superview?.layoutIfNeeded()
        }
    }

    /*
     override func selectionWillChange(_ textInput: UITextInput?) {
     super.selectionWillChange(textInput)
     debug("selectionWillChange")
     }

     override func selectionDidChange(_ textInput: UITextInput?) {
     super.selectionDidChange(textInput)
     debug("selectionDidChange")
     }
     */
    /// 引数の`textInput`は常に`nil`
    override func textWillChange(_ textInput: (any UITextInput)?) {
        super.textWillChange(textInput)

        let left = self.textDocumentProxy.documentContextBeforeInput ?? ""
        let center = self.textDocumentProxy.selectedText ?? ""
        let right = self.textDocumentProxy.documentContextAfterInput ?? ""
        debug("KeyboardViewController.textWillChange", left, center, right)

        Self.action.notifySomethingWillChange(left: left, center: center, right: right)
    }

    /// 引数の`textInput`は常に`nil`
    override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)

        let left = self.textDocumentProxy.documentContextBeforeInput ?? ""
        let center = self.textDocumentProxy.selectedText ?? ""
        let right = self.textDocumentProxy.documentContextAfterInput ?? ""
        debug("KeyboardViewController.textDidChange", left, center, right)

        // 入力欄がないときはnilが返り、Swiftのプロパティとして読むと停止する
        let documentIdentifier = self.textDocumentProxy.perform(#selector(getter: UITextDocumentProxy.documentIdentifier))?.takeUnretainedValue() as? UUID
        let isNewDocument = if let lastDocumentIdentifier, let documentIdentifier {
            lastDocumentIdentifier != documentIdentifier
        } else {
            false
        }
        let isHostChange = Self.action.notifyHostTextDidChange(left: left, center: center, right: right, isNewDocument: isNewDocument, variableStates: KeyboardViewController.variableStates)
        // このタイミングでクリップボードを確認する
        KeyboardViewController.variableStates.clipboardHistoryManager.checkUpdate()
        let isEditingInKeyboardTextField = Self.action.inputManager.displayedTextManager.isEditingInKeyboardTextField
        // 検索欄を開いている間は、proxyが検索欄の値を返すことがある
        if isHostChange, !isEditingInKeyboardTextField, let documentIdentifier {
            self.lastDocumentIdentifier = documentIdentifier
            self.hostReturnKeyType = self.textDocumentProxy.returnKeyType ?? .default
            if isNewDocument {
                KeyboardViewController.variableStates.moveToField(keyboardType: self.textDocumentProxy.keyboardType)
            }
            KeyboardViewController.variableStates.setTextContentType(self.textDocumentProxy.textContentType)
        }
        self.updateReturnKeyType(isEditingInKeyboardTextField: isEditingInKeyboardTextField)
    }

    /// 本文と検索欄のあいだで入力先が変わった
    func editingTargetDidChange(isEditingInKeyboardTextField: Bool) {
        // 前の入力先への取り消しを、次の入力先で使わない
        KeyboardViewController.variableStates.undoAction = nil
        self.updateReturnKeyType(isEditingInKeyboardTextField: isEditingInKeyboardTextField)
        // 未確定も終わっているので、「確定」の表示を戻す
        KeyboardViewController.variableStates.setEnterKeyState(Self.action.inputManager.getEnterKeyState())
    }

    /// 改行キーの表示を、入力先に合わせる
    private func updateReturnKeyType(isEditingInKeyboardTextField: Bool) {
        let type = isEditingInKeyboardTextField ? .default : self.hostReturnKeyType
        KeyboardViewController.variableStates.setUIReturnKeyType(type: type)
    }

    /// Reference: https://stackoverflow.com/questions/79077018/unable-to-open-main-app-from-action-extension-in-ios-18-previously-working-met
    @discardableResult func openURL(_ url: URL) -> Bool {
        var responder: UIResponder? = self
        while let r = responder {
            if let application = r as? UIApplication {
                application.open(url, options: [:], completionHandler: nil)
                return true
            }
            responder = r.next
        }
        return false
    }

    func openApp(scheme: String) {
        // 日本語のURLは使えないので、パーセントエンコーディングを適用する
        guard let encoded = scheme.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: encoded) else {
            debug("無効なschemeです", scheme, scheme.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? scheme)
            return
        }
        self.openURL(url)
    }
}
