import Foundation

public enum LearningMemoryStorage {
    private static let suffixes = [".loudstxt3", ".loudschars2", ".memorymetadata", ".louds"].flatMap { [$0, $0 + ".2"] }
        + [".pause", "learningMemory.txt", ChosenWordStore.fileName]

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
