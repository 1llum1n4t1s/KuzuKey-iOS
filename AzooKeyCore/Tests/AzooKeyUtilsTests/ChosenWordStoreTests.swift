import AzooKeyUtils
import XCTest

final class ChosenWordStoreTests: XCTestCase {
    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock {
            try FileManager.default.removeItem(at: directory)
        }
        return directory
    }

    private func choose(_ word: String, over shown: String, in store: ChosenWordStore) {
        store.record(reading: "はし", shown: shown, converted: "橋", committed: word)
    }

    func test_chosenWordIsKeptAcrossInstances() throws {
        let directory = try makeDirectory()
        choose("箸", over: "橋", in: ChosenWordStore(directory: directory))

        let store = ChosenWordStore(directory: directory)
        XCTAssertEqual(store.word(for: "はし"), "箸")
        XCTAssertNil(store.word(for: "はしら"))
        choose("端", over: "箸", in: store)
        XCTAssertEqual(ChosenWordStore(directory: directory).word(for: "はし"), "端")
    }

    func test_unchangedConversionIsNotFixed() throws {
        let store = ChosenWordStore(directory: try makeDirectory())
        choose("橋", over: "橋", in: store)
        XCTAssertNil(store.word(for: "はし"))
    }

    func test_choosingTheOriginalConversionReturnsToIt() throws {
        let store = ChosenWordStore(directory: try makeDirectory())
        choose("箸", over: "橋", in: store)
        choose("橋", over: "箸", in: store)
        XCTAssertNil(store.word(for: "はし"))
    }

    func test_katakanaNeedsTwoChoicesAndDoesNotReplaceARepeatedWordAtOnce() throws {
        let store = ChosenWordStore(directory: try makeDirectory())
        choose("箸", over: "橋", in: store)
        choose("箸", over: "箸", in: store)
        choose("ハシ", over: "箸", in: store)
        XCTAssertEqual(store.word(for: "はし"), "箸")
        choose("ハシ", over: "箸", in: store)
        XCTAssertEqual(store.word(for: "はし"), "ハシ")
    }

    func test_forgetsTheWord() throws {
        let directory = try makeDirectory()
        let store = ChosenWordStore(directory: directory)
        choose("箸", over: "橋", in: store)
        store.forget(word: "箸")
        XCTAssertNil(store.word(for: "はし"))
        XCTAssertNil(ChosenWordStore(directory: directory).word(for: "はし"))
    }

    func test_choosingTheOriginalConversionAfterForgettingDoesNotFixIt() throws {
        let store = ChosenWordStore(directory: try makeDirectory())
        choose("箸", over: "橋", in: store)
        store.forget(word: "箸")
        // 一覧は忘れる前のまま
        choose("橋", over: "箸", in: store)
        XCTAssertNil(store.word(for: "はし"))
    }

    func test_forgetsTheReading() throws {
        let store = ChosenWordStore(directory: try makeDirectory())
        choose("箸", over: "橋", in: store)
        store.record(reading: "かみ", shown: "神", converted: "神", committed: "紙")
        store.forget(reading: "はし")
        XCTAssertNil(store.word(for: "はし"))
        XCTAssertEqual(store.word(for: "かみ"), "紙")
    }

    func test_learningResetRemovesTheWords() throws {
        let directory = try makeDirectory()
        let store = ChosenWordStore(directory: directory)
        choose("箸", over: "橋", in: store)
        XCTAssertTrue(LearningMemoryStorage.removeAll(in: directory))
        store.discardCache()
        XCTAssertNil(store.word(for: "はし"))
    }

    func test_keepsWordsRecordedByAnotherInstance() throws {
        let directory = try makeDirectory()
        let first = ChosenWordStore(directory: directory)
        let second = ChosenWordStore(directory: directory)
        XCTAssertNil(first.word(for: "かみ"))
        second.record(reading: "かみ", shown: "神", converted: "神", committed: "紙")
        choose("箸", over: "橋", in: first)
        XCTAssertEqual(ChosenWordStore(directory: directory).word(for: "かみ"), "紙")
    }

    func test_unreadableFileIsNotOverwritten() throws {
        let directory = try makeDirectory()
        choose("箸", over: "橋", in: ChosenWordStore(directory: directory))
        let file = try XCTUnwrap(FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).first)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: file.path)
        let store = ChosenWordStore(directory: directory)
        store.record(reading: "かみ", shown: "神", converted: "神", committed: "紙")
        XCTAssertEqual(store.word(for: "かみ"), "紙")

        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path)
        XCTAssertEqual(ChosenWordStore(directory: directory).word(for: "はし"), "箸")
    }
}
