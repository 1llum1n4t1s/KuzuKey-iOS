// 絵文字の辞書を、公開されている元データから作る。使い方は README.md を参照。
import { createHash } from "node:crypto";
import { mkdir, readdir, rm } from "node:fs/promises";
import { join } from "node:path";

const mozcRevision = "59fc17c42765878ac73f2df8cea608e592fdf475";
const cldrTag = "release-49-1";

/** 元データ。版を固定し、中身が変わったら止める */
const sources = {
  emojiTest: {
    url: "https://www.unicode.org/Public/17.0.0/emoji/emoji-test.txt",
    sha256: "1d8a944f88d7952f7ef7c5167fef3c67995bcae24543949710231b03a201acda",
  },
  mozc: {
    url: `https://raw.githubusercontent.com/google/mozc/${mozcRevision}/src/data/emoji/emoji_data.tsv`,
    sha256: "cd469564e1cc4e5ec4dc4035cde38568e86da4528849ca7374c96bf628160572",
  },
  annotations: {
    url: `https://raw.githubusercontent.com/unicode-org/cldr/${cldrTag}/common/annotations/ja.xml`,
    sha256: "74b6889ca7ad882b547e388a1e36a576ab4bdf00d12f59381eea286be44b15d3",
  },
  derivedAnnotations: {
    url: `https://raw.githubusercontent.com/unicode-org/cldr/${cldrTag}/common/annotationsDerived/ja.xml`,
    sha256: "9e0c15fb0eeae7c7dd088cd082bcf55580a156a0e6b569f2ebc251b7b06c628f",
  },
};

/** 作る版。iOS 18.0〜18.3、18.4〜26.3、26.4 以降で使い分ける */
const targetVersions = [15.1, 16.0, 17.0];

/** 絵文字の候補の品詞・意味・評価値。変換器の辞書の形式に合わせる */
const dictionaryAttributes = "5\t5\t501\t-20";

/** 肌の色を分けた形だけが別の並びになる絵文字。色を除いた並び（コードポイント）から、元の絵文字を引く */
const multiPersonBases: Record<string, string> = {
  "1FAF1 200D 1FAF2": "1F91D",
  "1F9D1 200D 2764 200D 1F48B 200D 1F9D1": "1F48F",
  "1F9D1 200D 2764 200D 1F9D1": "1F491",
  "1F469 200D 1F91D 200D 1F468": "1F46B",
  "1F469 200D 1F91D 200D 1F469": "1F46D",
  "1F468 200D 1F91D 200D 1F468": "1F46C",
  "1F9D1 200D 1F430 200D 1F9D1": "1F46F",
  "1F468 200D 1F430 200D 1F468": "1F46F 200D 2642",
  "1F469 200D 1F430 200D 1F469": "1F46F 200D 2640",
  "1F9D1 200D 1FAEF 200D 1F9D1": "1F93C",
  "1F468 200D 1FAEF 200D 1F468": "1F93C 200D 2642",
  "1F469 200D 1FAEF 200D 1F469": "1F93C 200D 2640",
};

interface Emoji {
  text: string;
  version: number;
  group: string;
  variations: { text: string; version: number }[];
}

const repository = join(import.meta.dir, "../..");
const outputDirectory = join(repository, "EmojiDictionary");

async function download({ url, sha256 }: { url: string; sha256: string }): Promise<string> {
  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`${url}: ${response.status}`);
  }
  const data = new Uint8Array(await response.arrayBuffer());
  const actual = createHash("sha256").update(data).digest("hex");
  if (actual !== sha256) {
    throw new Error(`${url}: 中身が記録と違います（${actual}）`);
  }
  return new TextDecoder().decode(data);
}

const fromCodePoints = (codes: string) => String.fromCodePoint(...codes.split(" ").map((code) => parseInt(code, 16)));
const toCodePoints = (text: string) => [...text].map((character) => character.codePointAt(0)!.toString(16).toUpperCase()).join(" ");
/** 異体字セレクタを除いた形。元データごとに付け方が違うので、照合はこの形で行う */
const withoutSelector = (text: string) => text.replaceAll("\u{FE0F}", "");
const withoutSkinTone = (text: string) => text.replace(/[\u{1F3FB}-\u{1F3FF}]/gu, "");
const toHiragana = (text: string) =>
  text.replace(/[ァ-ヶ]/g, (character) => String.fromCharCode(character.charCodeAt(0) - 0x60));
const toKatakana = (text: string) =>
  text.replace(/[ぁ-ゖ]/g, (character) => String.fromCharCode(character.charCodeAt(0) + 0x60));

function parseEmojiTest(text: string): Emoji[] {
  const emojis = new Map<string, Emoji>();
  const variations: { text: string; version: number }[] = [];
  let group = "";
  for (const line of text.split(/\r?\n/)) {
    const groupName = line.match(/^# group: (.+)$/)?.[1];
    if (groupName) {
      group = groupName;
      continue;
    }
    const match = line.match(/^([0-9A-F ]+?)\s*; (\S+)\s*# \S+ E(\d+\.\d+) (.+)$/);
    if (match?.[2] !== "fully-qualified") {
      continue;
    }
    const emoji = fromCodePoints(match[1]);
    // 性別を組み合わせた家族は、iOS ではどれも同じような影絵で表示され、標準の絵文字キーボードにもない
    if (match[4].startsWith("family:") && /[👨👩]/u.test(emoji)) {
      continue;
    }
    const version = Number(match[3]);
    if (withoutSkinTone(emoji) === emoji) {
      emojis.set(withoutSelector(emoji), { text: emoji, version, group, variations: [] });
    } else {
      variations.push({ text: emoji, version });
    }
  }
  for (const variation of variations) {
    const key = withoutSkinTone(withoutSelector(variation.text));
    const baseCodes = multiPersonBases[toCodePoints(key)];
    const base = emojis.get(baseCodes ? fromCodePoints(baseCodes) : key);
    if (!base) {
      throw new Error(`元の絵文字が見つかりません: ${variation.text}`);
    }
    base.variations.push(variation);
  }
  return [...emojis.values()];
}

/** 絵文字ごとの、読みと検索語の元になる語 */
class Words {
  private readonly words = new Map<string, Set<string>>();

  add(emoji: string, words: string[]) {
    const key = withoutSelector(emoji);
    const known = this.words.get(key) ?? new Set();
    for (const word of words) {
      // 検索側と同じく、小文字とひらがなにそろえる
      const normalized = toHiragana(word.normalize("NFC").trim().toLowerCase()).replace(/[,\t]/g, "");
      if (normalized) {
        known.add(normalized);
      }
    }
    this.words.set(key, known);
  }

  /** 検索に使う語 */
  queries(emoji: Emoji): string[] {
    return [...(this.words.get(withoutSelector(emoji.text)) ?? [])].sort();
  }

  /** 変換に使う読み。かなと英数字だけの語に限る */
  readings(emoji: Emoji): string[] {
    const readings = this.queries(emoji)
      .map((word) => word.replace(/[・\s]/g, ""))
      .filter((word) => /^[ぁ-ゖー0-9a-z]+$/.test(word));
    return [...new Set(readings)].map(toKatakana);
  }
}

function addMozc(words: Words, text: string) {
  for (const line of text.split(/\r?\n/)) {
    if (!line || line.startsWith("#")) {
      continue;
    }
    const [, emoji, readings, , , descriptions] = line.split("\t");
    if (emoji) {
      // 説明の英字は「phone to」のような句の一部や略号で、切り離すと読みにならない
      const described = descriptions.split(" ").filter((word) => !/^[A-Za-z]+$/.test(word));
      words.add(emoji, [...readings.split(" "), ...described]);
    }
  }
}

function addAnnotations(words: Words, text: string) {
  const entities: Record<string, string> = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'" };
  for (const [, emoji, content] of text.matchAll(/<annotation cp="([^"]+)"[^>]*>([^<]*)<\/annotation>/g)) {
    const decoded = content.replace(/&(\w+);/g, (entity, name) => entities[name] ?? entity);
    // CLDR の `↑↑↑` は、上位の言語から引き継ぐという印
    words.add(emoji, decoded.split("|").filter((word) => !word.includes("↑")));
  }
}

function addOwnReadings(words: Words, text: string, known: Set<string>) {
  for (const line of text.split(/\r?\n/)) {
    if (!line || line.startsWith("#")) {
      continue;
    }
    const [emoji, readings] = line.split("\t");
    if (!readings || !known.has(withoutSelector(emoji))) {
      throw new Error(`readings.tsv の行を読めません: ${line}`);
    }
    words.add(emoji, readings.split(","));
  }
}

const [emojiTest, mozc, annotations, derivedAnnotations] = await Promise.all(
  [sources.emojiTest, sources.mozc, sources.annotations, sources.derivedAnnotations].map(download),
);
const emojis = parseEmojiTest(emojiTest);
const words = new Words();
addMozc(words, mozc);
addAnnotations(words, annotations);
addAnnotations(words, derivedAnnotations);
addOwnReadings(
  words,
  await Bun.file(join(import.meta.dir, "readings.tsv")).text(),
  new Set(emojis.map((emoji) => withoutSelector(emoji.text))),
);

for (const emoji of emojis) {
  // 国や地域の旗
  if (/^[\u{1F1E6}-\u{1F1FF}]{2}$/u.test(emoji.text)) {
    words.add(emoji.text, ["国旗", "こっき", "旗", "はた", "ふらっぐ"]);
  }
}

const unreadable = emojis.filter((emoji) => words.readings(emoji).length === 0);
if (unreadable.length > 0) {
  throw new Error(`読みのない絵文字があります: ${unreadable.map((emoji) => emoji.text).join(" ")}`);
}

await mkdir(outputDirectory, { recursive: true });
for (const file of await readdir(outputDirectory)) {
  if (/^emoji_(all|dict|genre)_E[\d.]+\.txt$/.test(file)) {
    await rm(join(outputDirectory, file));
  }
}
for (const target of targetVersions) {
  const available = emojis.filter((emoji) => emoji.version <= target);
  const all = available.map((emoji) => {
    const variations = emoji.variations.filter((variation) => variation.version <= target);
    return [emoji.text, words.queries(emoji).join(","), variations.map((variation) => variation.text).join(",")].join("\t");
  });
  const dictionary = available.flatMap((emoji) =>
    words.readings(emoji).map((reading) => `${reading}\t${emoji.text}\t${dictionaryAttributes}`),
  );
  const genres = new Map<string, string[]>();
  for (const emoji of available) {
    // キーボードの画面では、顔と人を1つの分類にまとめる
    const genre = ["Smileys & Emotion", "People & Body"].includes(emoji.group) ? "Smileys & People" : emoji.group;
    genres.set(genre, [...(genres.get(genre) ?? []), emoji.text]);
  }
  const genre = [...genres].map(([name, values]) => `${name}\t${values.join(",")}`);

  const version = target.toFixed(1);
  for (const [name, lines] of Object.entries({ all, dict: dictionary, genre })) {
    await Bun.write(join(outputDirectory, `emoji_${name}_E${version}.txt`), lines.join("\n") + "\n");
  }
  console.log(`E${version}: 絵文字 ${available.length}、読み ${dictionary.length}`);
}
