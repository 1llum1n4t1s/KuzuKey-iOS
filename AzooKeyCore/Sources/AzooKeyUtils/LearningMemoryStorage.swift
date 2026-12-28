import Foundation

/// 変換器と`ChosenWordStore`が学習を保存したファイル
public enum LearningMemoryStorage {
    /// 変換器の消去と同じ対象と、選び直した表記
    private static let suffixes = [".loudstxt3", ".loudschars2", ".memorymetadata", ".louds"].flatMap { [$0, $0 + ".2"] }
        + [".pause", "learningMemory.txt", ChosenWordStore.fileName]

    /// 残っている学習のファイルを消す。変換器の消去は、1つでも失敗すると残りを消さず、失敗も知らせない。
    /// - Returns: 何も残っていないと確かめられたかどうか
    public static func removeAll(in directory: URL) -> Bool {
        for file in files(in: directory) ?? [] {
            try? FileManager.default.removeItem(at: file)
        }
        return files(in: directory)?.isEmpty ?? false
    }

    private static func files(in directory: URL) -> [URL]? {
        try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { file in suffixes.contains { file.lastPathComponent.hasSuffix($0) } }
    }
}
