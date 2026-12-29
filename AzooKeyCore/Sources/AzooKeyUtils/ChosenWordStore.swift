import Foundation

/// 1文節の読みを、先頭の候補から選び直した表記。同じ読みだけを打ったときに先頭へ出すために残す。
/// 変換器の学習は点を足すだけなので、選び直しても先頭が変わらないことがある。
public final class ChosenWordStore {
    /// 学習と一緒に消せるように、`LearningMemoryStorage`の対象に含める
    static let fileName = "chosenWords.json"
    private static let capacity = 1000

    private struct Entry: Codable, Equatable {
        var reading: String
        var word: String
        var count: Int

        /// カタカナは、変換を確かめるために選ぶことがあるので、1度では先頭にしない
        var isEstablished: Bool {
            count >= 2 || !word.unicodeScalars.allSatisfy { ("ァ"..."ヶ").contains($0) || $0 == "ー" }
        }
    }

    private let fileURL: URL
    /// 新しいものほど後ろ。まだ読んでいなければnil
    private var cache: [Entry]?

    public init(directory: URL) {
        self.fileURL = directory.appendingPathComponent(Self.fileName, isDirectory: false)
    }

    /// 読みに対して先頭へ出す表記
    public func word(for reading: String) -> String? {
        self.loadedEntries().last { $0.reading == reading && $0.isEstablished }?.word
    }

    /// 1文節の読みを確定したことを記録する。
    /// - Parameters:
    ///   - shown: 先頭に出していた表記
    ///   - converted: 選び直しを反映する前に先頭だった表記
    ///   - committed: 確定した表記
    public func record(reading: String, shown: String, converted: String, committed: String) {
        let isLed = self.word(for: reading) == shown
        if shown == committed {
            guard isLed else {
                return
            }
            self.update { entries in
                if let index = entries.lastIndex(where: { $0.reading == reading && $0.word == committed }), entries[index].count < 2 {
                    entries[index].count += 1
                }
            }
        } else if converted == committed {
            self.update { entries in
                entries.removeAll { $0.reading == reading }
            }
        } else {
            self.update { entries in
                let previous = entries.last { $0.reading == reading && $0.word == committed }?.count ?? 0
                let entry = Entry(reading: reading, word: committed, count: previous + 1)
                entries.removeAll {
                    $0.reading == reading && ($0.word == committed || entry.isEstablished || $0.count < 2)
                }
                entries.append(entry)
                entries.removeFirst(max(0, entries.count - Self.capacity))
            }
        }
    }

    /// 読みに対する表記を忘れて、変換に任せる
    public func forget(reading: String) {
        guard self.loadedEntries().contains(where: { $0.reading == reading }) else {
            return
        }
        self.update { entries in
            entries.removeAll { $0.reading == reading }
        }
    }

    /// 表記を、読みによらず忘れる
    public func forget(word: String) {
        guard self.loadedEntries().contains(where: { $0.word == word }) else {
            return
        }
        self.update { entries in
            entries.removeAll { $0.word == word }
        }
    }

    /// 次に使うときにファイルから読み直す
    public func discardCache() {
        self.cache = nil
    }

    private func loadedEntries() -> [Entry] {
        if let cache {
            return cache
        }
        let entries = self.readFile() ?? []
        self.cache = entries
        return entries
    }

    /// - Returns: ファイルがあるのに読めなければnil
    private func readFile() -> [Entry]? {
        do {
            let data = try Data(contentsOf: self.fileURL)
            return (try? JSONDecoder().decode([Entry].self, from: data)) ?? []
        } catch CocoaError.fileReadNoSuchFile {
            return []
        } catch {
            return nil
        }
    }

    private func update(_ body: (inout [Entry]) -> Void) {
        let stored = self.readFile()
        var entries = stored ?? self.loadedEntries()
        body(&entries)
        self.cache = entries
        guard let stored, entries != stored, let data = try? JSONEncoder().encode(entries) else {
            return
        }
        try? data.write(to: self.fileURL, options: .atomic)
    }
}
