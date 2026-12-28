import AzooKeyUtils
import Foundation
import Testing

struct ChosenWordStoreTests {
    private let directories = TemporaryDirectories()

    private func choose(_ word: String, over shown: String, in store: ChosenWordStore) {
        store.record(reading: "はし", shown: shown, converted: "橋", committed: word)
    }

    @Test func chosenWordIsKeptAcrossInstances() throws {
        let directory = try directories.make()
        choose("箸", over: "橋", in: ChosenWordStore(directory: directory))

        let store = ChosenWordStore(directory: directory)
        #expect(store.word(for: "はし") == "箸")
        #expect(store.word(for: "はしら") == nil)
        choose("端", over: "箸", in: store)
        #expect(ChosenWordStore(directory: directory).word(for: "はし") == "端")
    }

    @Test func unchangedConversionIsNotFixed() throws {
        let store = ChosenWordStore(directory: try directories.make())
        choose("橋", over: "橋", in: store)
        #expect(store.word(for: "はし") == nil)
    }

    @Test func choosingTheOriginalConversionReturnsToIt() throws {
        let store = ChosenWordStore(directory: try directories.make())
        choose("箸", over: "橋", in: store)
        choose("橋", over: "箸", in: store)
        #expect(store.word(for: "はし") == nil)
    }

    @Test func katakanaNeedsTwoChoicesAndDoesNotReplaceARepeatedWordAtOnce() throws {
        let store = ChosenWordStore(directory: try directories.make())
        choose("箸", over: "橋", in: store)
        choose("箸", over: "箸", in: store)
        choose("ハシ", over: "箸", in: store)
        #expect(store.word(for: "はし") == "箸")
        choose("ハシ", over: "箸", in: store)
        #expect(store.word(for: "はし") == "ハシ")
    }

    @Test func unchangedWordsAreNotWrittenAgain() throws {
        let directory = try directories.make()
        let store = ChosenWordStore(directory: directory)
        choose("箸", over: "橋", in: store)
        choose("箸", over: "箸", in: store)
        let file = directory.appendingPathComponent("chosenWords.json")
        let date = Date(timeIntervalSince1970: 1_000_000)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
        func modificationDate() throws -> Date? {
            try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date
        }

        choose("箸", over: "箸", in: store)
        #expect(try modificationDate() == date)
        choose("端", over: "箸", in: store)
        #expect(try modificationDate() != date)
        #expect(ChosenWordStore(directory: directory).word(for: "はし") == "端")
    }

    @Test func forgetsTheWord() throws {
        let directory = try directories.make()
        let store = ChosenWordStore(directory: directory)
        choose("箸", over: "橋", in: store)
        store.forget(word: "箸")
        #expect(store.word(for: "はし") == nil)
        #expect(ChosenWordStore(directory: directory).word(for: "はし") == nil)
    }

    @Test func choosingTheOriginalConversionAfterForgettingDoesNotFixIt() throws {
        let store = ChosenWordStore(directory: try directories.make())
        choose("箸", over: "橋", in: store)
        store.forget(word: "箸")
        // 一覧は忘れる前のまま
        choose("橋", over: "箸", in: store)
        #expect(store.word(for: "はし") == nil)
    }

    @Test func forgetsTheReading() throws {
        let store = ChosenWordStore(directory: try directories.make())
        choose("箸", over: "橋", in: store)
        store.record(reading: "かみ", shown: "神", converted: "神", committed: "紙")
        store.forget(reading: "はし")
        #expect(store.word(for: "はし") == nil)
        #expect(store.word(for: "かみ") == "紙")
    }

    @Test func learningResetRemovesTheWords() throws {
        let directory = try directories.make()
        let store = ChosenWordStore(directory: directory)
        choose("箸", over: "橋", in: store)
        #expect(LearningMemoryStorage.removeAll(in: directory))
        store.discardCache()
        #expect(store.word(for: "はし") == nil)
    }

    @Test func keepsWordsRecordedByAnotherInstance() throws {
        let directory = try directories.make()
        let first = ChosenWordStore(directory: directory)
        let second = ChosenWordStore(directory: directory)
        #expect(first.word(for: "かみ") == nil)
        second.record(reading: "かみ", shown: "神", converted: "神", committed: "紙")
        choose("箸", over: "橋", in: first)
        #expect(ChosenWordStore(directory: directory).word(for: "かみ") == "紙")
    }

    @Test func unreadableFileIsNotOverwritten() throws {
        let directory = try directories.make()
        choose("箸", over: "橋", in: ChosenWordStore(directory: directory))
        let file = try #require(FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).first)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: file.path)
        let store = ChosenWordStore(directory: directory)
        store.record(reading: "かみ", shown: "神", converted: "神", committed: "紙")
        #expect(store.word(for: "かみ") == "紙")

        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path)
        #expect(ChosenWordStore(directory: directory).word(for: "はし") == "箸")
    }
}
