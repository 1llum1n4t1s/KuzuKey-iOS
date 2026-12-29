/// キーボードの表示域の上に、iOSが余白を足しているかどうかを見分ける。
///
/// キーボードを出したまま別のアプリへ移って戻ると、iOSが余白を足し、同じアプリの中では付いたままになる。
/// 余白の有無は拡張機能から読めないので、入力先のアプリの通知の順番から求める。
public struct SystemTopMarginTracker<Host: Equatable & Sendable>: Sendable {
    private var host: Host?
    private var hasResigned = false
    public private(set) var hasMargin = false

    public init() {}

    /// キーボードが表示されるとき。`host`は表示のたびに変わる。
    public mutating func appear(host: Host) {
        // 前の入力先が前面から外れていなければ、同じアプリの中で入力欄を選び直しただけ
        if hasResigned {
            hasMargin = false
        }
        self.host = host
        hasResigned = false
    }

    /// 入力先のアプリが前面から外れるとき
    public mutating func resignActive(host: Host) {
        if host == self.host {
            hasResigned = true
        }
    }

    /// 入力先のアプリが前面に戻ったとき
    public mutating func becomeActive(host: Host) {
        guard host == self.host else {
            return
        }
        if hasResigned {
            // 通知センターなどを開いて閉じただけで、表示し直していない
            hasResigned = false
        } else {
            // 新しく開いたアプリでは、表示したあとにこの通知が届かない
            hasMargin = true
        }
    }
}
