// キーボードで選べる書体を、公式の配布物から取り出す。使い方は README.md を参照。
import { createHash } from "node:crypto";
import { mkdir, mkdtemp, readdir, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { basename, join } from "node:path";

const googleFonts = "https://raw.githubusercontent.com/google/fonts/e44c4b011a820c2cbe2fd2cfa8052037d7edb571/ofl";
const roundedMplus = "https://raw.githubusercontent.com/google/fonts/bc0a790ea62a542b47a4ba2478249c0625057ae4/ofl/mplusrounded1c";
const plex = "https://raw.githubusercontent.com/IBM/plex/763c36ef9117782905ae010056dfbe8fd2653a25/packages/plex-sans-jp/fonts/complete/ttf/hinted";

/** 圧縮ファイルに入っているものは、`url`を圧縮ファイル、名前を中のファイル名とする */
const archives: Record<string, string[]> = {
  "https://github.com/LINE/seed/releases/download/v20260828/seed-v20260828.zip": ["LINESeedJP-Regular.ttf", "LINESeedJP-Bold.ttf"],
  "https://github.com/yuru7/PlemolJP/releases/download/v3.1.0/PlemolJP_v3.1.0.zip": ["PlemolJP-Regular.ttf", "PlemolJP-Bold.ttf"],
  "https://github.com/yuru7/udev-gothic/releases/download/v2.2.0/UDEVGothic_v2.2.0.zip": ["UDEVGothicJPDOC-Regular.ttf", "UDEVGothicJPDOC-Bold.ttf"],
  "https://github.com/yuru7/moralerspace/releases/download/v2.0.0/MoralerspaceJPDOC_v2.0.0.zip": [
    "MoralerspaceNeonJPDOC-Regular.ttf",
    "MoralerspaceNeonJPDOC-Bold.ttf",
  ],
};

const files: Record<string, string> = {
  "NotoSansJP-VF.ttf": "https://raw.githubusercontent.com/notofonts/noto-cjk/Sans2.004/Sans/Variable/TTF/Subset/NotoSansJP-VF.ttf",
  "MPLUS2-VF.ttf": `${googleFonts}/mplus2/MPLUS2%5Bwght%5D.ttf`,
  "Murecho-VF.ttf": `${googleFonts}/murecho/Murecho%5Bwght%5D.ttf`,
  ...Object.fromEntries(["Regular", "Medium", "Bold"].flatMap((weight) => [
    [`IBMPlexSansJP-${weight}.ttf`, `${plex}/IBMPlexSansJP-${weight}.ttf`],
    [`MPLUSRounded1c-${weight}.ttf`, `${roundedMplus}/MPLUSRounded1c-${weight}.ttf`],
    [`ZenKakuGothicNew-${weight}.ttf`, `${googleFonts}/zenkakugothicnew/ZenKakuGothicNew-${weight}.ttf`],
  ])),
};

/** 取り出した書体の sha256。中身が変わったら止める */
const hashes: Record<string, string> = await Bun.file(join(import.meta.dir, "hashes.json")).json();

/** Windows では、付属の tar が zip を展開できる */
const unzip = process.platform === "win32" ? [join(process.env.SystemRoot!, "System32/tar.exe"), "-xf"] : ["unzip", "-q"];

async function download(url: string): Promise<Uint8Array> {
  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`取得できません（${response.status}）: ${url}`);
  }
  return new Uint8Array(await response.arrayBuffer());
}

const output = join(import.meta.dir, "../../KeyboardFonts");
const fonts = new Map<string, Uint8Array>();
const work = await mkdtemp(join(tmpdir(), "kuzukey-keyboard-fonts-"));
try {
  for (const [name, url] of Object.entries(files)) {
    fonts.set(name, await download(url));
  }
  for (const [index, [url, names]] of Object.entries(archives).entries()) {
    const directory = join(work, String(index));
    await mkdir(directory);
    await Bun.write(join(directory, "archive.zip"), await download(url));
    const extracted = Bun.spawnSync([...unzip, "archive.zip"], { cwd: directory });
    if (!extracted.success) {
      throw new Error(`展開できません: ${url}\n${extracted.stderr}`);
    }
    const entries = await readdir(directory, { recursive: true });
    for (const name of names) {
      const entry = entries.find((entry) => basename(entry) === name);
      if (!entry) {
        throw new Error(`${name} がありません: ${url}`);
      }
      fonts.set(name, await Bun.file(join(directory, entry)).bytes());
    }
  }
} finally {
  await rm(work, { recursive: true });
}

for (const [name, data] of [...fonts].sort(([a], [b]) => (a < b ? -1 : 1))) {
  const hash = createHash("sha256").update(data).digest("hex");
  if (hashes[name] !== hash) {
    throw new Error(`${name} の sha256 が記録と違います: ${hash}`);
  }
}
await mkdir(output, { recursive: true });
for (const [name, data] of fonts) {
  await Bun.write(join(output, name), data);
}
console.log(`${fonts.size}個の書体を書き出しました`);
