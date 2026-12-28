import AzooKeyUtils
import Foundation
import KanaKanjiConverterModule
import Testing

struct UserDictionaryMigrationTests {
    func makeEntry(id: Int, word: String) -> UserDictionaryEntryCore {
        .init(ruby: "てんぷれ", word: word, isVerb: false, isPersonName: false, isPlaceName: false, id: id, isTemplateMode: false, formatLiteral: nil)
    }

    @Test func migrate_known_single_placeholder_merges_into_date_format() {
        let date = DateTemplateLiteral(format: "yyyy/MM/dd", type: .western, language: .japanese, delta: "0", deltaUnit: 1)
        let tpl = TemplateData(template: date.export(), name: "Today")
        let entry = makeEntry(id: 1, word: "prefix {{Today}} suffix")
        let (migrated, report) = UserDictionaryMigrator.migrate(entries: [entry], templates: [tpl])
        #expect(report.migratedCount == 1)
        #expect(report.skippedCount == 0)
        #expect(report.unsupportedEntryIDs.isEmpty)
        #expect(migrated.count == 1)
        #expect(migrated[0].isTemplateMode)
        #expect(migrated[0].word == "")
        #expect(migrated[0].formatLiteral != nil)
        // 逆変換してDateTemplateLiteralを取り出し、formatにprefix/suffixが入っていることを確認
        let td = TemplateData(template: migrated[0].formatLiteral!, name: "")
        guard let migratedDate = td.literal as? DateTemplateLiteral else {
            Issue.record("Expected DateTemplateLiteral"); return
        }
        // v3.0.2から、前後の文字列はICUの日付パターンとして解釈されないよう
        // シングルクォートで囲んで保存している。この保存形式を維持する。
        #expect(migratedDate.format == "'prefix 'yyyy/MM/dd' suffix'")
    }

    @Test func migrate_unknown_single_placeholder_skipped() {
        let entry = makeEntry(id: 2, word: "{{Unknown}}")
        let (migrated, report) = UserDictionaryMigrator.migrate(entries: [entry], templates: [])
        #expect(report.migratedCount == 0)
        #expect(report.skippedCount == 1)
        #expect(report.unsupportedEntryIDs.isEmpty)
        #expect(migrated[0].word == "{{Unknown}}")
        #expect(!migrated[0].isTemplateMode)
        #expect(migrated[0].formatLiteral == nil)
    }

    @Test func migrate_multiple_placeholders_unsupported() {
        let entry = makeEntry(id: 3, word: "{{Date}} {{Time}}")
        let (migrated, report) = UserDictionaryMigrator.migrate(entries: [entry], templates: [])
        #expect(report.migratedCount == 0)
        #expect(report.skippedCount == 0)
        #expect(report.unsupportedEntryIDs == [3])
        #expect(UserDictionaryMigrator.isUnsupportedLegacy(word: migrated[0].word))
    }

    @Test func random_with_prefix_suffix_is_unsupported() {
        let tpl = TemplateData(template: RandomTemplateLiteral(value: .int(from: 1, to: 6)).export(), name: "Rand")
        let entry = makeEntry(id: 4, word: "X {{Rand}} Y")
        let (_, report) = UserDictionaryMigrator.migrate(entries: [entry], templates: [tpl])
        #expect(report.migratedCount == 0)
        #expect(report.unsupportedEntryIDs == [4])
    }

    @Test func random_without_affixes_migrates() {
        let tpl = TemplateData(template: RandomTemplateLiteral(value: .int(from: 1, to: 6)).export(), name: "Rand")
        let entry = makeEntry(id: 6, word: "{{Rand}}")
        let (migrated, report) = UserDictionaryMigrator.migrate(entries: [entry], templates: [tpl])
        #expect(report.migratedCount == 1)
        #expect(migrated[0].isTemplateMode)
        #expect(migrated[0].word == "")
        #expect(TemplateData(template: migrated[0].formatLiteral!, name: "").literal.export() == tpl.literal.export())
    }

    @Test func random_strings_survive_export_and_import() {
        let strings = ["Good morning", "a\"b", "c\\d"]
        var literal: any TemplateLiteralProtocol = RandomTemplateLiteral(value: .string(strings))
        for _ in 0 ..< 2 {
            let exported = TemplateLiteralStorage.export(literal)
            literal = TemplateData(template: exported, name: "").literal
            #expect((literal as? RandomTemplateLiteral)?.value == .string(strings))
        }
    }

    @Test func legacy_random_strings_are_unescaped_once() {
        let strings = ["Good morning", "a\"b", "c\\d", "e\\sf"]
        // 変換器のexport()は、以前の版が保存していた2回エスケープした形になる
        let legacy = RandomTemplateLiteral(value: .string(strings)).export()

        let restored = TemplateLiteralStorage.unescapingLegacyRandomStrings(legacy)
        #expect((TemplateData(template: restored, name: "").literal as? RandomTemplateLiteral)?.value == .string(strings))

        let (migrated, _) = UserDictionaryMigrator.migrate(
            entries: [makeEntry(id: 9, word: "{{挨拶}}")],
            templates: [TemplateData(template: legacy, name: "挨拶")]
        )
        #expect((TemplateData(template: migrated[0].formatLiteral!, name: "").literal as? RandomTemplateLiteral)?.value == .string(strings))
    }

    /// 以前の版で編集を重ねて壊れた文字列が、元の文字列に戻ること
    @Test func repeatedly_escaped_random_strings_are_repaired() {
        for strings in [["Good morning", "a\"b", "c\\d"], ["おはよう ございます"], ["a", "b", "c"]] {
            var legacy = RandomTemplateLiteral(value: .string(strings)).export()
            for _ in 0 ..< 3 {
                let restored = TemplateLiteralStorage.unescapingLegacyRandomStrings(legacy)
                #expect((TemplateData(template: restored, name: "").literal as? RandomTemplateLiteral)?.value == .string(strings))
                // 以前の版での編集は、壊れた文字列を読み込んで書き出す
                legacy = TemplateData(template: legacy, name: "").literal.export()
            }
        }
    }

    /// 版1のデータは、壊れた文字列を1回分だけ戻して保存していることがある
    @Test func partially_unescaped_random_strings_are_repaired() {
        func template(_ value: String) -> String {
            "<random type=\"string\" value=\"\(value)\">"
        }
        for value in ["Good\\bsmorning,a\\bdb,c\\bbd", "Good\\bbsmorning,a\\bbdb,c\\bbbd"] {
            #expect(TemplateLiteralStorage.repairingRandomStrings(template(value)) == template("Good\\smorning,a\\db,c\\bd"))
        }
    }

    @Test func correct_random_strings_are_not_changed_by_the_repair() {
        for strings in [["Good morning", "a\"b"], ["c\\d", "e\\sf"], ["¯\\_(ツ)_/¯"], ["おはよう"], ["Good morning"]] {
            let exported = TemplateLiteralStorage.export(RandomTemplateLiteral(value: .string(strings)))
            #expect(TemplateLiteralStorage.repairingRandomStrings(exported) == exported)
        }
    }

    @Test func backslashes_typed_by_the_user_survive_the_legacy_unescaping() {
        for strings in [["a", "\\n"], ["C:\\temp", "x"], ["\\nu", "\\theta"]] {
            let restored = TemplateLiteralStorage.unescapingLegacyRandomStrings(RandomTemplateLiteral(value: .string(strings)).export())
            #expect((TemplateData(template: restored, name: "").literal as? RandomTemplateLiteral)?.value == .string(strings))
        }
    }

    @Test func random_double_range_is_made_finite() {
        for (from, to) in [(Double.nan, 1), (-Double.infinity, .infinity), (-Double.greatestFiniteMagnitude, .greatestFiniteMagnitude)] {
            let literal = TemplateLiteralStorage.sanitizing(RandomTemplateLiteral(value: .double(from: from, to: to)).export())
            guard case let .double(from: left, to: right) = (TemplateData(template: literal, name: "").literal as? RandomTemplateLiteral)?.value else {
                Issue.record("Expected a double range"); continue
            }
            #expect(left <= right && (right - left).isFinite)
        }
        let valid = RandomTemplateLiteral(value: .double(from: -0.5, to: 1.5)).export()
        #expect(TemplateLiteralStorage.sanitizing(valid) == valid)
        #expect(TemplateLiteralStorage.double(from: "inf") == nil)
        #expect(TemplateLiteralStorage.double(from: "1e308") == nil)
        #expect(TemplateLiteralStorage.double(from: "1.5") == 1.5)
    }

    @Test func out_of_range_date_delta_is_clamped() {
        let date = DateTemplateLiteral(format: "yyyy", type: .western, language: .japanese, delta: "200000000000000", deltaUnit: 86400)
        let clamped = TemplateLiteralStorage.clampingDateDelta(date.export())
        #expect((TemplateData(template: clamped, name: "").literal as? DateTemplateLiteral)?.delta == "1000000000")
    }

    @Test func dictionary_lines_register_each_part_of_speech() {
        var entry = makeEntry(id: 7, word: "a\tb\nc")
        entry.isPersonName = true
        entry.isPlaceName = true
        let columns = UserDictionaryLineBuilder.lines(for: entry).map { $0.split(separator: "\t").map(String.init) }
        #expect(columns.map(\.count) == [6, 6])
        #expect(columns.map { $0[1] } == ["a b c", "a b c"])
        #expect(columns[0][2] != columns[1][2])
    }

    @Test func dictionary_lines_do_not_conjugate_templates() {
        var entry = makeEntry(id: 8, word: "走る")
        entry.ruby = "はしる"
        entry.isVerb = true
        entry.isTemplateMode = true
        entry.formatLiteral = TemplateLiteralStorage.export(RandomTemplateLiteral(value: .int(from: 1, to: 6)))
        let lines = UserDictionaryLineBuilder.lines(for: entry)
        #expect(lines.count == 1)
        #expect(lines.first?.split(separator: "\t").dropFirst().first.map(String.init) == entry.formatLiteral)
    }

    @Test func missing_legacy_dictionary_setting_uses_default() {
        #expect(AdditionalSystemDictionarySettingKey.enabledDictionaryNames(stored: nil) == ["emoji"])
        #expect(AdditionalSystemDictionarySettingKey.enabledDictionaryNames(stored: []) == [])
    }

    @Test func date_prefix_suffix_are_quoted_in_format() {
        // prefix contains ASCII letters that could be interpreted as pattern letters if not quoted
        let date = DateTemplateLiteral(format: "yyyy", type: .western, language: .japanese, delta: "0", deltaUnit: 1)
        let tpl = TemplateData(template: date.export(), name: "年")
        let entry = makeEntry(id: 5, word: "year={{年}}")
        let (migrated, _) = UserDictionaryMigrator.migrate(entries: [entry], templates: [tpl])
        let td = TemplateData(template: migrated[0].formatLiteral!, name: "")
        guard let migratedDate = td.literal as? DateTemplateLiteral else {
            Issue.record("Expected DateTemplateLiteral"); return
        }
        // prefix should be quoted to avoid being parsed as pattern letters
        #expect(migratedDate.format == "'year='yyyy")
    }
}
