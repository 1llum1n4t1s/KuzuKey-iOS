import Foundation

struct LayeredSettings {
    private static let overridesKey = "local_setting_overrides"

    let shared: UserDefaults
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

    @MainActor func store(_ value: Any, over sharedValue: Any?, forKey key: String, writeShared: () throws -> Void) rethrows {
        if local == nil || canWriteShared() {
            try writeShared()
            setOverride(nil, forKey: key)
            updateRevision(forKey: key)
        } else {
            setOverride(.init(base: sharedValue, revision: revision(forKey: key), value: value), forKey: key)
        }
    }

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
