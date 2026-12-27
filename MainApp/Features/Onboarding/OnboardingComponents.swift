import KeyboardViews
import SwiftUI

/// 案内の一番下に固定する操作。
struct OnboardingFooter<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 4) {
            content
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: MainAppDesign.imageMaximumWidth)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }
}

/// 「設定」アプリの1行の絵。写真と違い、暗い配色や英語の表示にも合う。
struct SettingsRowFigure: View {
    enum Accessory {
        case chevron
        case toggle(isOn: Bool)
    }

    let title: Text
    var systemImage: String?
    let accessory: Accessory

    var body: some View {
        HStack(spacing: 12) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 14))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Color(.systemGray), in: .rect(cornerRadius: 6))
            }
            title
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            switch accessory {
            case .chevron:
                Image(systemName: "chevron.right")
                    .font(.footnote.bold())
                    .foregroundStyle(.tertiary)
            case let .toggle(isOn):
                Capsule()
                    .fill(isOn ? Color.green : Color(.systemFill))
                    .frame(width: 50, height: 30)
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        Circle()
                            .fill(.white)
                            .shadow(radius: 1)
                            .padding(2)
                    }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
    }
}

/// 「設定」アプリでの操作を、繰り返し動く絵で見せる。
struct AddKeyboardDemo: View {
    enum Phase: CaseIterable {
        case app, pressKeyboard, keyboards, turnOn

        var showsKeyboards: Bool {
            self == .keyboards || self == .turnOn
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if reduceMotion {
                AddKeyboardDemoFrame(phase: .turnOn)
            } else {
                PhaseAnimator(Phase.allCases) { phase in
                    AddKeyboardDemoFrame(phase: phase)
                } animation: { phase in
                    .easeInOut(duration: 0.35).delay(phase == .app ? 1.6 : 0.8)
                }
            }
        }
        // 絵の大きさは決まっているので、文字の大きさの設定には合わせない
        .dynamicTypeSize(.large)
        .accessibilityHidden(true)
    }
}

struct AddKeyboardDemoFrame: View {
    let phase: AddKeyboardDemo.Phase

    var body: some View {
        VStack(spacing: 12) {
            Group {
                if phase.showsKeyboards {
                    Text("キーボード")
                } else {
                    Text(verbatim: "KuzuKey")
                }
            }
            .font(.headline)
            ZStack(alignment: .top) {
                if phase.showsKeyboards {
                    group {
                        SettingsRowFigure(title: Text(verbatim: "KuzuKey"), accessory: .toggle(isOn: phase == .turnOn))
                    }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    group {
                        SettingsRowFigure(title: Text("キーボード"), systemImage: "keyboard.fill", accessory: .chevron)
                            .background(phase == .pressKeyboard ? Color(.systemFill) : .clear)
                    }
                    .transition(.move(edge: .leading).combined(with: .opacity))
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "hand.point.up.left.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(.primary)
                    .shadow(color: Color(.systemBackground), radius: 1)
                    .scaleEffect(phase == .pressKeyboard || phase == .turnOn ? 0.85 : 1, anchor: .topLeading)
                    .offset(x: phase.showsKeyboards ? -10 : -60, y: 24)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: 340)
        .frame(height: 160)
        .background(Color(.systemGroupedBackground), in: .rect(cornerRadius: 20))
        .clipShape(.rect(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(Color(.separator))
        }
    }

    private func group(@ViewBuilder content: () -> some View) -> some View {
        content()
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(.rect(cornerRadius: 12))
    }
}
