import CoreText
import KeyboardThemes
import SwiftUI

public enum KeyboardFont: String, CaseIterable, Identifiable, Sendable {
    case system
    case ibmPlexSansJP = "ibm-plex-sans-jp"
    case notoSansJP = "noto-sans-jp"
    case mPlus2 = "m-plus-2"
    case mPlusRounded1c = "m-plus-rounded-1c"
    case murecho
    case zenKakuGothicNew = "zen-kaku-gothic-new"
    case lineSeedJP = "line-seed-jp"
    case udevGothicJPDOC = "udev-gothic-jpdoc"
    case plemolJP = "plemoljp"
    case moralerspaceNeonJPDOC = "moralerspace-neon-jpdoc"

    enum Source: Equatable {
        case variable(String)
        case fixed(String, hasMedium: Bool)
    }

    public var id: Self { self }

    public var name: String? {
        switch self {
        case .system: nil
        case .ibmPlexSansJP: "IBM Plex Sans JP"
        case .notoSansJP: "Noto Sans JP"
        case .mPlus2: "M PLUS 2"
        case .mPlusRounded1c: "M PLUS Rounded 1c"
        case .murecho: "Murecho"
        case .zenKakuGothicNew: "Zen Kaku Gothic New"
        case .lineSeedJP: "LINE Seed JP"
        case .udevGothicJPDOC: "UDEV Gothic JPDOC"
        case .plemolJP: "PlemolJP"
        case .moralerspaceNeonJPDOC: "Moralerspace Neon JPDOC"
        }
    }

    public var isMonospaced: Bool {
        switch self {
        case .udevGothicJPDOC, .plemolJP, .moralerspaceNeonJPDOC: true
        default: false
        }
    }

    var source: Source? {
        switch self {
        case .system: nil
        case .ibmPlexSansJP: .fixed("IBMPlexSansJP", hasMedium: true)
        case .notoSansJP: .variable("NotoSansJP-VF")
        case .mPlus2: .variable("MPLUS2-VF")
        case .mPlusRounded1c: .fixed("MPLUSRounded1c", hasMedium: true)
        case .murecho: .variable("Murecho-VF")
        case .zenKakuGothicNew: .fixed("ZenKakuGothicNew", hasMedium: true)
        case .lineSeedJP: .fixed("LINESeedJP", hasMedium: false)
        case .udevGothicJPDOC: .fixed("UDEVGothicJPDOC", hasMedium: false)
        case .plemolJP: .fixed("PlemolJP", hasMedium: false)
        case .moralerspaceNeonJPDOC: .fixed("MoralerspaceNeonJPDOC", hasMedium: false)
        }
    }

    func fileName(for weight: ThemeFontWeight) -> String? {
        switch source {
        case nil:
            nil
        case let .variable(name):
            name
        case let .fixed(name, hasMedium):
            if weight.rawValue >= ThemeFontWeight.semibold.rawValue {
                name + "-Bold"
            } else if hasMedium, weight == .medium {
                name + "-Medium"
            } else {
                name + "-Regular"
            }
        }
    }

    static let directory: URL? = {
        let bundles = [
            Bundle.main.resourceURL,
            Bundle.main.builtInPlugInsURL?.appending(path: "Keyboard.appex", directoryHint: .isDirectory),
        ]
        return bundles
            .compactMap { $0?.appending(path: "KeyboardFonts", directoryHint: .isDirectory) }
            .first { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
    }()

    public static var licenseText: String? {
        directory.flatMap { try? String(contentsOf: $0.appending(path: "LICENSE.txt"), encoding: .utf8) }
    }

    @MainActor private static var descriptors: [String: CTFontDescriptor] = [:]

    @MainActor private static func descriptor(fileName: String) -> CTFontDescriptor? {
        if let descriptor = descriptors[fileName] {
            return descriptor
        }
        guard let url = directory?.appending(path: fileName + ".ttf"),
              let descriptor = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first else {
            return nil
        }
        descriptors[fileName] = descriptor
        return descriptor
    }

    @MainActor func customFont(size: CGFloat, weight: ThemeFontWeight) -> UIFont? {
        guard let source, let fileName = fileName(for: weight), var descriptor = Self.descriptor(fileName: fileName) else {
            return nil
        }
        if case .variable = source {
            let weightAxis: Int = 0x7767_6874
            descriptor = CTFontDescriptorCreateCopyWithVariation(descriptor, weightAxis as CFNumber, CGFloat(weight.rawValue * 100))
        }
        return CTFontCreateWithFontDescriptor(descriptor, size, nil) as UIFont
    }

    @MainActor func measuringFont(size: CGFloat, weight: ThemeFontWeight) -> UIFont {
        customFont(size: size, weight: weight) ?? .systemFont(ofSize: size, weight: weight.uiFontWeight)
    }

    @MainActor public func textFont(size: CGFloat, weight: ThemeFontWeight = .regular) -> KeyboardTextFont {
        guard let font = customFont(size: size, weight: weight) else {
            return KeyboardTextFont(font: .system(size: size, weight: weight.weight), insets: EdgeInsets())
        }
        let standard = UIFont.systemFont(ofSize: size)
        return KeyboardTextFont(
            font: Font(font as CTFont),
            insets: EdgeInsets(
                top: standard.ascender - font.ascender,
                leading: 0,
                bottom: font.descender - standard.descender,
                trailing: 0
            )
        )
    }
}

public struct KeyboardTextFont {
    let font: Font
    let insets: EdgeInsets
}

public extension View {
    func keyboardFont(_ textFont: KeyboardTextFont) -> some View {
        self.font(textFont.font).padding(textFont.insets)
    }
}

extension ThemeFontWeight {
    var uiFontWeight: UIFont.Weight {
        switch self {
        case .ultraLight: .ultraLight
        case .thin: .thin
        case .light: .light
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        case .black: .black
        }
    }
}
