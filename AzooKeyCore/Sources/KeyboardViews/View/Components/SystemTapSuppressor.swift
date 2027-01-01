#if os(iOS)
import UIKit

public final class SystemTapSuppressor: UIGestureRecognizer {
    override public func shouldReceive(_ event: UIEvent) -> Bool {
        for recognizer in view?.window?.gestureRecognizers ?? [] where Self.isSystemTap(recognizer) {
            recognizer.isEnabled = false
        }
        return false
    }

    private static func isSystemTap(_ recognizer: UIGestureRecognizer) -> Bool {
        recognizer is UITapGestureRecognizer && type(of: recognizer) != UITapGestureRecognizer.self
    }
}
#endif
