import AzooKeyUtils
import KanaKanjiConverterModule
import XCTest

final class UserDictionaryMigrationTests: XCTestCase {
    func makeEntry(id: Int, word: String) -> UserDictionaryEntryCore {
        .init(ruby: "てんぷれ", word: word, isVerb: false, isPersonName: false, isPlaceName: false, id: id, isTemplateMode: false, formatLiteral: nil)
    }

    func test_migrate_known_single_placeholder_merges_into_date_format() {
        let date = DateTemplateLiteral(format: "yyyy/MM/dd", type: .western, language: .japanese, delta: "0", deltaUnit: 1)
        let tpl = TemplateData(template: date.export(), name: "Today")
        let entry = makeEntry(id: 1, word: "prefix {{Today}} suffix")
        let (migrated, report) = UserDictionaryMigrator.migrate(entries: [entry], templates: [tpl])
        XCTAssertEqual(report.migratedCount, 1)
        XCTAssertEqual(report.skippedCount, 0)
        XCTAssertTrue(report.unsupportedEntryIDs.isEmpty)
        XCTAssertEqual(migrated.count, 1)
        XCTAssertTrue(migrated[0].isTemplateMode)
        XCTAssertEqual(migrated[0].word, "")
        XCTAssertNotNil(migrated[0].formatLiteral)
        // 逆変換してDateTemplateLiteralを取り出し、formatにprefix/suffixが入っていることを確認
        let td = TemplateData(template: migrated[0].formatLiteral!, name: "")
        guard let migratedDate = td.literal as? DateTemplateLiteral else {
            XCTFail("Expected DateTemplateLiteral"); return
        }
        // v3.0.2から、前後の文字列はICUの日付パターンとして解釈されないよう
        // シングルクォートで囲んで保存している。この保存形式を維持する。
        XCTAssertEqual(migratedDate.format, "'prefix 'yyyy/MM/dd' suffix'")
    }

    func test_migrate_unknown_single_placeholder_skipped() {
        let entry = makeEntry(id: 2, word: "{{Unknown}}")
        let (migrated, report) = UserDictionaryMigrator.migrate(entries: [entry], templates: [])
        XCTAssertEqual(report.migratedCount, 0)
        XCTAssertEqual(report.skippedCount, 1)
        XCTAssertTrue(report.unsupportedEntryIDs.isEmpty)
        XCTAssertEqual(migrated[0].word, "{{Unknown}}")
        XCTAssertFalse(migrated[0].isTemplateMode)
        XCTAssertNil(migrated[0].formatLiteral)
    }

    func test_migrate_multiple_placeholders_unsupported() {
        let entry = makeEntry(id: 3, word: "{{Date}} {{Time}}")
        let (migrated, report) = UserDictionaryMigrator.migrate(entries: [entry], templates: [])
        XCTAssertEqual(report.migratedCount, 0)
        XCTAssertEqual(report.skippedCount, 0)
        XCTAssertEqual(report.unsupportedEntryIDs, [3])
        XCTAssertTrue(UserDictionaryMigrator.isUnsupportedLegacy(word: migrated[0].word))
    }

    func test_random_with_prefix_suffix_is_unsupported() {
        let tpl = TemplateData(template: RandomTemplateLiteral(value: .int(from: 1, to: 6)).export(), name: "Rand")
        let entry = makeEntry(id: 4, word: "X {{Rand}} Y")
        let (_, report) = UserDictionaryMigrator.migrate(entries: [entry], templates: [tpl])
        XCTAssertEqual(report.migratedCount, 0)
        XCTAssertEqual(report.unsupportedEntryIDs, [4])
    }

    func test_random_without_affixes_migrates() {
        let tpl = TemplateData(template: RandomTemplateLiteral(value: .int(from: 1, to: 6)).export(), name: "Rand")
        let entry = makeEntry(id: 6, word: "{{Rand}}")
        let (migrated, report) = UserDictionaryMigrator.migrate(entries: [entry], templates: [tpl])
        XCTAssertEqual(report.migratedCount, 1)
        XCTAssertTrue(migrated[0].isTemplateMode)
        XCTAssertEqual(migrated[0].word, "")
        XCTAssertEqual(TemplateData(template: migrated[0].formatLiteral!, name: "").literal.export(), tpl.literal.export())
    }

    func test_random_strings_survive_export_and_import() {
        let strings = ["Good morning", "a\"b", "c\\d"]
        var literal: any TemplateLiteralProtocol = RandomTemplateLiteral(value: .string(strings))
        for _ in 0 ..< 2 {
            let exported = TemplateLiteralStorage.export(literal)
            literal = TemplateData(template: exported, name: "").literal
            XCTAssertEqual((literal as? RandomTemplateLiteral)?.value, .string(strings))
        }
    }

    func test_legacy_random_strings_are_unescaped_once() {
        let strings = ["Good morning", "a\"b", "c\\d", "e\\sf"]
        // 変換器のexport()は、以前の版が保存していた2回エスケープした形になる
        let legacy = RandomTemplateLiteral(value: .string(strings)).export()

        let restored = TemplateLiteralStorage.unescapingLegacyRandomStrings(legacy)
        XCTAssertEqual((TemplateData(template: restored, name: "").literal as? RandomTemplateLiteral)?.value, .string(strings))

        let (migrated, _) = UserDictionaryMigrator.migrate(
            entries: [makeEntry(id: 9, word: "{{挨拶}}")],
            templates: [TemplateData(template: legacy, name: "挨拶")]
        )
        XCTAssertEqual((TemplateData(template: migrated[0].formatLiteral!, name: "").literal as? RandomTemplateLiteral)?.value, .string(strings))
    }

    /// 以前の版で編集を重ねて壊れた文字列が、元の文字列に戻ること
    func test_repeatedly_escaped_random_strings_are_repaired() {
        for strings in [["Good morning", "a\"b", "c\\d"], ["おはよう ございます"], ["a", "b", "c"]] {
            var legacy = RandomTemplateLiteral(value: .string(strings)).export()
            for _ in 0 ..< 3 {
                let restored = TemplateLiteralStorage.unescapingLegacyRandomStrings(legacy)
                XCTAssertEqual((TemplateData(template: restored, name: "").literal as? RandomTemplateLiteral)?.value, .string(strings))
                // 以前の版での編集は、壊れた文字列を読み込んで書き出す
                legacy = TemplateData(template: legacy, name: "").literal.export()
            }
        }
    }

    /// 版1のデータは、壊れた文字列を1回分だけ戻して保存していることがある
    func test_partially_unescaped_random_strings_are_repaired() {
        func template(_ value: String) -> String {
            "<random type=\"string\" value=\"\(value)\">"
        }
        for value in ["Good\\bsmorning,a\\bdb,c\\bbd", "Good\\bbsmorning,a\\bbdb,c\\bbbd"] {
            XCTAssertEqual(TemplateLiteralStorage.repairingRandomStrings(template(value)), template("Good\\smorning,a\\db,c\\bd"))
        }
    }

    func test_correct_random_strings_are_not_changed_by_the_repair() {
        for strings in [["Good morning", "a\"b"], ["c\\d", "e\\sf"], ["¯\\_(ツ)_/¯"], ["おはよう"], ["Good morning"]] {
            let exported = TemplateLiteralStorage.export(RandomTemplateLiteral(value: .string(strings)))
            XCTAssertEqual(TemplateLiteralStorage.repairingRandomStrings(exported), exported)
        }
    }

    func test_backslashes_typed_by_the_user_survive_the_legacy_unescaping() {
        for strings in [["a", "\\n"], ["C:\\temp", "x"], ["\\nu", "\\theta"]] {
            let restored = TemplateLiteralStorage.unescapingLegacyRandomStrings(RandomTemplateLiteral(value: .string(strings)).export())
            XCTAssertEqual((TemplateData(template: restored, name: "").literal as? RandomTemplateLiteral)?.value, .string(strings))
        }
    }

    func test_random_double_range_is_made_finite() {
        for (from, to) in [(Double.nan, 1), (-Double.infinity, .infinity), (-Double.greatestFiniteMagnitude, .greatestFiniteMagnitude)] {
            let literal = TemplateLiteralStorage.sanitizing(RandomTemplateLiteral(value: .double(from: from, to: to)).export())
            guard case let .double(from: left, to: right) = (TemplateData(template: literal, name: "").literal as? RandomTemplateLiteral)?.value else {
                XCTFail("Expected a double range"); continue
            }
            XCTAssertTrue(left <= right && (right - left).isFinite)
        }
        let valid = RandomTemplateLiteral(value: .double(from: -0.5, to: 1.5)).export()
        XCTAssertEqual(TemplateLiteralStorage.sanitizing(valid), valid)
        XCTAssertNil(TemplateLiteralStorage.double(from: "inf"))
        XCTAssertNil(TemplateLiteralStorage.double(from: "1e308"))
        XCTAssertEqual(TemplateLiteralStorage.double(from: "1.5"), 1.5)
    }

    func test_out_of_range_date_delta_is_clamped() {
        let date = DateTemplateLiteral(format: "yyyy", type: .western, language: .japanese, delta: "200000000000000", deltaUnit: 86400)
        let clamped = TemplateLiteralStorage.clampingDateDelta(date.export())
        XCTAssertEqual((TemplateData(template: clamped, name: "").literal as? DateTemplateLiteral)?.delta, "1000000000")
    }

    func test_dictionary_lines_register_each_part_of_speech() {
        var entry = makeEntry(id: 7, word: "a\tb\nc")
        entry.isPersonName = true
        entry.isPlaceName = true
        let columns = UserDictionaryLineBuilder.lines(for: entry).map { $0.split(separator: "\t").map(String.init) }
        XCTAssertEqual(columns.map(\.count), [6, 6])
        XCTAssertEqual(columns.map { $0[1] }, ["a b c", "a b c"])
        XCTAssertNotEqual(columns[0][2], columns[1][2])
    }

    func test_dictionary_lines_do_not_conjugate_templates() {
        var entry = makeEntry(id: 8, word: "走る")
        entry.ruby = "はしる"
        entry.isVerb = true
        entry.isTemplateMode = true
        entry.formatLiteral = TemplateLiteralStorage.export(RandomTemplateLiteral(value: .int(from: 1, to: 6)))
        let lines = UserDictionaryLineBuilder.lines(for: entry)
        XCTAssertEqual(lines.count, 1)
        XCTAssertEqual(lines.first?.split(separator: "\t").dropFirst().first.map(String.init), entry.formatLiteral)
    }

    func test_missing_legacy_dictionary_setting_uses_default() {
        XCTAssertEqual(AdditionalSystemDictionarySettingKey.enabledDictionaryNames(stored: nil), ["emoji"])
        XCTAssertEqual(AdditionalSystemDictionarySettingKey.enabledDictionaryNames(stored: []), [])
    }

    func test_date_prefix_suffix_are_quoted_in_format() {
        // prefix contains ASCII letters that could be interpreted as pattern letters if not quoted
        let date = DateTemplateLiteral(format: "yyyy", type: .western, language: .japanese, delta: "0", deltaUnit: 1)
        let tpl = TemplateData(template: date.export(), name: "年")
        let entry = makeEntry(id: 5, word: "year={{年}}")
        let (migrated, _) = UserDictionaryMigrator.migrate(entries: [entry], templates: [tpl])
        let td = TemplateData(template: migrated[0].formatLiteral!, name: "")
        guard let migratedDate = td.literal as? DateTemplateLiteral else {
            XCTFail("Expected DateTemplateLiteral"); return
        }
        // prefix should be quoted to avoid being parsed as pattern letters
        XCTAssertEqual(migratedDate.format, "'year='yyyy")
    }
}
