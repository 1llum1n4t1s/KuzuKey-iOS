import AzooKeyUtils
import Testing

struct UserDictionaryWordFilterTests {
    @Test func preservesVariationSelector16() {
        let word = "♨️"

        #expect(UserDictionaryWordFilter.filter(word, denylist: []) == word)
    }

    @Test func appliesDenylistWithoutVariationSelector16() {
        #expect(UserDictionaryWordFilter.filter("♨️", denylist: ["♨"]) == nil)
    }

    @Test func returnsNonDeniedWord() {
        #expect(UserDictionaryWordFilter.filter("温泉", denylist: ["♨"]) == "温泉")
    }
}
