import Foundation

/// 本体アプリとキーボードで共有する設定の読み書き。
///
/// フルアクセスがないと、キーボードはApp Groupを読めても書けない。そのときは、変更した値をキーボード側に控える。
/// 控えには変更前の共有の値と版も残し、本体アプリで設定が変わったら、控えを捨てて本体アプリの値に従う。
/// 値だけでは、変えてから元に戻したことに気付けないので、共有へ書くたびに版を変える。
struct LayeredSettings {
    private static let overridesKey = "local_setting_overrides"

    let shared: UserDefaults
    /// キーボード側の保存先。本体アプリでは`nil`にする。
    let local: UserDefaults?
    let canWriteShared: @MainActor () -> Bool

    private struct Override {
        var base: Any?
        var revision: String?
        var value: Any

        init(base: Any?, revision: String?, value: Any) {
            self.base = base
            self.revision = revision
            self.value = value
        }

        init?(_ stored: Any?) {
            guard let stored = stored as? [String: Any], let value = stored["value"] else {
                return nil
            }
            self.init(base: stored["base"], revision: stored["revision"] as? String, value: value)
        }

        var stored: [String: Any] {
            var stored = ["value": value]
            stored["base"] = base
            stored["revision"] = revision
            return stored
        }

        func isBased(on shared: Any?, revision: String?) -> Bool {
            guard self.revision == revision else { return false }
            return switch (base, shared) {
            case (nil, nil): true
            case let (base?, shared?): (base as? NSObject)?.isEqual(shared) ?? false
            default: false
            }
        }
    }

    private func revisionKey(for key: String) -> String {
        "setting_revision." + key
    }

    private func revision(forKey key: String) -> String? {
        shared.string(forKey: revisionKey(for: key))
    }

    private func updateRevision(forKey key: String) {
        shared.set(UUID().uuidString, forKey: revisionKey(for: key))
    }

    private func override(forKey key: String) -> Override? {
        Override(local?.dictionary(forKey: Self.overridesKey)?[key])
    }

    private func setOverride(_ override: Override?, forKey key: String) {
        guard let local else { return }
        var overrides = local.dictionary(forKey: Self.overridesKey) ?? [:]
        overrides[key] = override?.stored
        local.set(overrides, forKey: Self.overridesKey)
    }

    /// 共有の値`shared`に、キーボード側の控えを重ねた値。
    func resolve(_ shared: Any?, forKey key: String) -> Any? {
        guard let override = override(forKey: key) else {
            return shared
        }
        guard override.isBased(on: shared, revision: revision(forKey: key)) else {
            setOverride(nil, forKey: key)
            return shared
        }
        return override.value
    }

    func object(forKey key: String) -> Any? {
        resolve(shared.object(forKey: key), forKey: key)
    }

    @MainActor func set(_ value: Any, forKey key: String) {
        store(value, over: shared.object(forKey: key), forKey: key) {
            shared.set(value, forKey: key)
        }
    }

    /// 共有の保存先へ書けるときは`writeShared`を呼び、書けないときは控えに残す。
    @MainActor func store(_ value: Any, over sharedValue: Any?, forKey key: String, writeShared: () throws -> Void) rethrows {
        if local == nil || canWriteShared() {
            // 書き込みに失敗したときに控えを失わないよう、書けてから消す
            try writeShared()
            setOverride(nil, forKey: key)
            updateRevision(forKey: key)
        } else {
            setOverride(.init(base: sharedValue, revision: revision(forKey: key), value: value), forKey: key)
        }
    }

    /// フルアクセスが許可されたあとに、控えていた`UserDefaults`の値を共有の保存先へ移す。
    @MainActor func moveOverridesToShared(except excludedKeys: Set<String>) {
        guard let local, canWriteShared() else { return }
        for key in (local.dictionary(forKey: Self.overridesKey) ?? [:]).keys where !excludedKeys.contains(key) {
            let sharedValue = shared.object(forKey: key)
            if let override = override(forKey: key), override.isBased(on: sharedValue, revision: revision(forKey: key)) {
                shared.set(override.value, forKey: key)
                updateRevision(forKey: key)
            }
            setOverride(nil, forKey: key)
        }
    }
}
