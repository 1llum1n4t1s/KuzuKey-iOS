import SwiftUI

struct KeyLamp: Equatable {
    var color: Color
    var isLit: Bool
}

struct KeyLampRow: View {
    let lamps: [KeyLamp]
    let scale: CGFloat
    let unlitColor: Color

    var body: some View {
        HStack(spacing: 6 * scale) {
            ForEach(lamps.indices, id: \.self) { index in
                lampView(lamps[index])
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func lampView(_ lamp: KeyLamp) -> some View {
        Capsule()
            .fill(lamp.isLit ? lamp.color : unlitColor.opacity(0.18))
            .frame(width: (lamp.isLit ? 14 : 6) * scale, height: 6 * scale)
            .shadow(color: lamp.isLit ? lamp.color.opacity(0.9) : .clear, radius: 4 * scale)
    }
}
