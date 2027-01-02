import SwiftUI

struct KuzuKeyMark: View {
    let size: CGFloat

    var body: some View {
        KuzuKeyMarkShape()
            .frame(width: size, height: size)
            .accessibilityElement()
            .accessibilityAddTraits(.isImage)
    }
}

private struct KuzuKeyMarkShape: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let placement = CGAffineTransform(translationX: rect.midX - side / 2, y: rect.midY - side / 2)
            .scaledBy(x: side / 1024, y: side / 1024)
        let edge = StrokeStyle(lineWidth: 28, lineJoin: .round)
        let mirror = CGAffineTransform(translationX: 1024, y: 0).scaledBy(x: -1, y: 1)
        var mark = Path()
        for leaf in [Self.topLeaf, Self.sideLeaf, Self.sideLeaf.applying(mirror)] {
            mark = mark.union(leaf).union(leaf.strokedPath(edge))
        }
        mark = mark.subtracting(Self.crystal)
        mark = mark.union(Self.stem.strokedPath(StrokeStyle(lineWidth: 66, lineCap: .round)))
        return mark.applying(placement)
    }

    private nonisolated static var topLeaf: Path {
        Path { path in
            path.move(to: .init(x: 512, y: 62))
            path.addCurve(to: .init(x: 710, y: 292), control1: .init(x: 552, y: 62), control2: .init(x: 710, y: 212))
            path.addCurve(to: .init(x: 572, y: 520), control1: .init(x: 710, y: 372), control2: .init(x: 622, y: 462))
            path.addLine(to: .init(x: 512, y: 560))
            path.addLine(to: .init(x: 452, y: 520))
            path.addCurve(to: .init(x: 314, y: 292), control1: .init(x: 402, y: 462), control2: .init(x: 314, y: 372))
            path.addCurve(to: .init(x: 512, y: 62), control1: .init(x: 314, y: 212), control2: .init(x: 472, y: 62))
            path.closeSubpath()
        }
    }

    private nonisolated static var sideLeaf: Path {
        Path { path in
            path.move(to: .init(x: 54, y: 605))
            path.addCurve(to: .init(x: 262, y: 415), control1: .init(x: 54, y: 560), control2: .init(x: 190, y: 415))
            path.addCurve(to: .init(x: 468, y: 590), control1: .init(x: 345, y: 415), control2: .init(x: 425, y: 505))
            path.addLine(to: .init(x: 468, y: 660))
            path.addCurve(to: .init(x: 290, y: 842), control1: .init(x: 425, y: 690), control2: .init(x: 395, y: 842))
            path.addCurve(to: .init(x: 54, y: 605), control1: .init(x: 210, y: 842), control2: .init(x: 54, y: 650))
            path.closeSubpath()
        }
    }

    private nonisolated static var crystal: Path {
        Path { path in
            path.addLines([
                .init(x: 512, y: 375), .init(x: 581, y: 433), .init(x: 563, y: 658),
                .init(x: 512, y: 707), .init(x: 461, y: 658), .init(x: 443, y: 433),
            ])
            path.closeSubpath()
        }
    }

    private nonisolated static var stem: Path {
        Path { path in
            path.move(to: .init(x: 512, y: 735))
            path.addCurve(to: .init(x: 466, y: 940), control1: .init(x: 512, y: 820), control2: .init(x: 500, y: 880))
        }
    }
}
