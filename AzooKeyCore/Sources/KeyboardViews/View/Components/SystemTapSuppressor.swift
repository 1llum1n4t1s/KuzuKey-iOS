#if os(iOS)
import UIKit

/// iOS 27 が、キーボードのウィンドウに後から付けるタップの認識器を止める。
///
/// その認識器はウィンドウの上端から約16ptのタップを先に受け取るので、変換候補やバーのボタンが、上側の3分の1ほどで反応しなくなる。
/// 付く時期は決まっていないため、触れるたびに確かめる。自身はタッチを受け取らない。
public final class SystemTapSuppressor: UIGestureRecognizer {
    override public func shouldReceive(_ event: UIEvent) -> Bool {
        for recognizer in view?.window?.gestureRecognizers ?? [] where Self.isSystemTap(recognizer) {
            recognizer.isEnabled = false
        }
        return false
    }

    /// 非公開の型の名前には頼らず、`UITapGestureRecognizer`から派生した型かどうかで見分ける。
    private static func isSystemTap(_ recognizer: UIGestureRecognizer) -> Bool {
        recognizer is UITapGestureRecognizer && type(of: recognizer) != UITapGestureRecognizer.self
    }
}
#endif
