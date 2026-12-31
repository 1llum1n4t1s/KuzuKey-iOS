//
//  OpenSourceSoftWaresLicenseView.swift
//  MainApp
//
//  Created by ensan on 2020/09/21.
//  Copyright © 2020 ensan. All rights reserved.
//

import Foundation
import KeyboardViews
import SwiftUI

struct OpenSourceSoftwaresLicenseView: View {
    private let license_mecab = """
    MeCab is copyrighted free software by Taku Kudo <taku@chasen.org> and
    Nippon Telegraph and Telephone Corporation, and is released under
    any of the GPL (see the file GPL), the LGPL (see the file LGPL), or the
    BSD License (see the file BSD).
    """

    private let license_ipadic = """
    Copyright 2000, 2001, 2002, 2003 Nara Institute of Science
    and Technology.  All Rights Reserved.

    Use, reproduction, and distribution of this software is permitted.
    Any copy of this software, whether in its original form or modified,
    must include both the above copyright notice and the following
    paragraphs.

    Nara Institute of Science and Technology (NAIST),
    the copyright holders, disclaims all warranties with regard to this
    software, including all implied warranties of merchantability and
    fitness, in no event shall NAIST be liable for
    any special, indirect or consequential damages or any damages
    whatsoever resulting from loss of use, data or profits, whether in an
    action of contract, negligence or other tortuous action, arising out
    of or in connection with the use or performance of this software.

    A large portion of the dictionary entries
    originate from ICOT Free Software.  The following conditions for ICOT
    Free Software applies to the current dictionary as well.

    Each User may also freely distribute the Program, whether in its
    original form or modified, to any third party or parties, PROVIDED
    that the provisions of Section 3 ("NO WARRANTY") will ALWAYS appear
    on, or be attached to, the Program, which is distributed substantially
    in the same form as set out herein and that such intended
    distribution, if actually made, will neither violate or otherwise
    contravene any of the laws and regulations of the countries having
    jurisdiction over the User or the intended distribution itself.

    NO WARRANTY

    The program was produced on an experimental basis in the course of the
    research and development conducted during the project and is provided
    to users as so produced on an experimental basis.  Accordingly, the
    program is provided without any warranty whatsoever, whether express,
    implied, statutory or otherwise.  The term "warranty" used herein
    includes, but is not limited to, any warranty of the quality,
    performance, merchantability and fitness for a particular purpose of
    the program and the nonexistence of any infringement or violation of
    any right of any third party.

    Each user of the program will agree and understand, and be deemed to
    have agreed and understood, that there is no warranty whatsoever for
    the program and, accordingly, the entire risk arising from or
    otherwise connected with the program is assumed by the user.

    Therefore, neither ICOT, the copyright holder, or any other
    organization that participated in or was otherwise related to the
    development of the program and their respective officials, directors,
    officers and other employees shall be held liable for any and all
    damages, including, without limitation, general, special, incidental
    and consequential damages, arising out of or otherwise in connection
    with the use or inability to use the program or any product, material
    or result produced or otherwise obtained by using the program,
    regardless of whether they have been advised of, or otherwise had
    knowledge of, the possibility of such damages at any time during the
    project or thereafter.  Each user will be deemed to have agreed to the
    foregoing by his or her commencement of use of the program.  The term
    "use" as used herein includes, but is not limited to, the use,
    modification, copying and distribution of the program and the
    production of secondary products from the program.

    In the case where the program, whether in its original form or
    modified, was distributed or delivered to or received by a user from
    any person, organization or entity other than ICOT, unless it makes or
    grants independently of ICOT any specific warranty to the user in
    writing, such person, organization or entity, will also be exempted
    from and not be held liable to the user for any such damages as noted
    above as far as the program is concerned.
    """

    private let license_mozc = """
    Copyright 2010-2018, Google Inc.
    All rights reserved.

    Redistribution and use in source and binary forms, with or without
    modification, are permitted provided that the following conditions are
    met:

      * Redistributions of source code must retain the above copyright
        notice, this list of conditions and the following disclaimer.
      * Redistributions in binary form must reproduce the above
        copyright notice, this list of conditions and the following disclaimer
        in the documentation and/or other materials provided with the
        distribution.
      * Neither the name of Google Inc. nor the names of its
        contributors may be used to endorse or promote products derived from
        this software without specific prior written permission.

    THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
    "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
    LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
    A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
    OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
    SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
    LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
    DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
    THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
    (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
    OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
    """

    private let license_unicode = """
    UNICODE LICENSE V3

    COPYRIGHT AND PERMISSION NOTICE

    Copyright © 2001–2026 Unicode, Inc.

    NOTICE TO USER: Carefully read the following legal agreement. BY
    DOWNLOADING, INSTALLING, COPYING OR OTHERWISE USING DATA FILES, AND/OR
    SOFTWARE, YOU UNEQUIVOCALLY ACCEPT, AND AGREE TO BE BOUND BY, ALL OF THE
    TERMS AND CONDITIONS OF THIS AGREEMENT. IF YOU DO NOT AGREE, DO NOT
    DOWNLOAD, INSTALL, COPY, DISTRIBUTE OR USE THE DATA FILES OR SOFTWARE.

    Permission is hereby granted, free of charge, to any person obtaining a
    copy of data files and any associated documentation (the "Data Files") or
    software and any associated documentation (the "Software") to deal in the
    Data Files or Software without restriction, including without limitation
    the rights to use, copy, modify, merge, publish, distribute, and/or sell
    copies of the Data Files or Software, and to permit persons to whom the
    Data Files or Software are furnished to do so, provided that either (a)
    this copyright and permission notice appear with all copies of the Data
    Files or Software, or (b) this copyright and permission notice appear in
    associated Documentation.

    THE DATA FILES AND SOFTWARE ARE PROVIDED "AS IS", WITHOUT WARRANTY OF ANY
    KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
    MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT OF
    THIRD PARTY RIGHTS.

    IN NO EVENT SHALL THE COPYRIGHT HOLDER OR HOLDERS INCLUDED IN THIS NOTICE
    BE LIABLE FOR ANY CLAIM, OR ANY SPECIAL INDIRECT OR CONSEQUENTIAL DAMAGES,
    OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS,
    WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION,
    ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THE DATA
    FILES OR SOFTWARE.

    Except as contained in this notice, the name of a copyright holder shall
    not be used in advertising or otherwise to promote the sale, use or other
    dealings in these Data Files or Software without prior written
    authorization of the copyright holder.

    SPDX-License-Identifier: Unicode-3.0

    ----------------------------------------------------------------------

    Additional Licenses

    This section contains software notices and/or additional terms for
    licensed components included within the CLDR repository.

    ----------------------------------------------------------------------

    Unicode Technical Standard #35, Unicode Common Locale Data & Rules (CLDR)
    made available in this repository is protected by copyright, and
    permission must be obtained from Unicode, Inc. prior to any
    reproduction, modification, or other use not permitted by the Unicode
    Terms of Use <https://www.unicode.org/copyright.html>. Specifically, you
    may make copies of this publication and may annotate and translate it
    solely for personal or internal business purposes and not for public
    distribution, provided that any such permitted copies and modifications
    fully reproduce all copyright and other legal notices contained in the
    original. You may not make copies of or modifications to this
    publication for public distribution, or incorporate it in whole or in
    part into any product or publication without the express written
    permission of Unicode. Notwithstanding the foregoing, you may within
    this repository provide comments and propose changes to this standard
    and may make copies/forks solely for such purposes provided that you
    reproduce this copyright notice and these terms of use in any such
    copy/fork.
    """

    var body: some View {
        Form {
            Section {
                Text("本アプリケーションは多くのオープンソースソフトウェアを用いて作成されています。この場を借りて感謝申し上げます。")
            }
            Group {
                Section {
                    Text(verbatim: "SudachiDict").font(.title).padding()
                    Text("本アプリケーションは基礎的な語彙の基盤としてSudachiDictを使用しています。")

                    FallbackLink("License", destination: "https://github.com/WorksApplications/SudachiDict/blob/develop/LICENSE-2.0.txt")
                    FallbackLink(verbatim: "SudachiDict", destination: "https://github.com/WorksApplications/SudachiDict")
                }
                Section {
                    Text(verbatim: "IPAdic").font(.title).padding()
                    Text("本アプリケーションは基礎的な語彙の基盤としてIPAdicを使用しています。")
                    Text(license_ipadic)
                }
                Section {
                    Text(verbatim: "MeCab").font(.title).padding()
                    Text("本アプリケーションは形態素解析器としてMeCabを使用しています。")
                    FallbackLink(verbatim: "MeCab: Yet Another Part-of-Speech and Morphological Analyzer", destination: "https://taku910.github.io/mecab/")
                    Text(license_mecab)
                }
                Section {
                    Text(verbatim: "mecab-ipadic-NEologd").font(.title).padding()
                    Text("本アプリケーションは固有名詞などの解析のためmecab-ipadic-NEologdを使用しています。")
                    FallbackLink("License", destination: "https://github.com/neologd/mecab-ipadic-neologd/blob/master/COPYING")
                    FallbackLink(verbatim: "mecab-ipadic-NEologd : Neologism dictionary for MeCab", destination: "https://github.com/neologd/mecab-ipadic-neologd")
                }
                Section {
                    Text(verbatim: "Mozc").font(.title).padding()
                    Text("本アプリケーションはMozcの一部のデータを利用しています。")
                    FallbackLink(verbatim: "BSD 3-Clause \"New\" or \"Revised\" License", destination: "https://github.com/google/mozc/blob/master/LICENSE")
                    FallbackLink(verbatim: "Mozc", destination: "https://github.com/google/mozc")
                    Text(verbatim: license_mozc)
                }
                Section {
                    Text(verbatim: "Unicode").font(.title).padding()
                    Text("本アプリケーションは絵文字の一覧と読みにUnicodeの絵文字データとCLDRを使用しています。")
                    FallbackLink(verbatim: "Unicode CLDR", destination: "https://github.com/unicode-org/cldr")
                    Text(verbatim: license_unicode)
                }
                if let license = KeyboardFont.licenseText {
                    Section {
                        Text("フォント").font(.title).padding()
                        Text("本アプリケーションはキーボードの文字に次のフォントを使用しています。")
                        Text(verbatim: license)
                    }
                }
                Section {
                    Text(verbatim: "japanese-word2vec-model-builder").font(.title).padding()
                    Text("本アプリケーションは変換精度の向上のためjapanese-word2vec-model-builderを使用しています。")
                    FallbackLink("License", destination: "https://github.com/shiroyagicorp/japanese-word2vec-model-builder/blob/master/LICENSE")
                    FallbackLink(verbatim: "Japanese Word2Vec Model Builder", destination: "https://github.com/shiroyagicorp/japanese-word2vec-model-builder")
                }

                Group {
                    Section {
                        Text(verbatim: "Kaomojitoka to Google IME Dictionary").font(.title).padding()
                        Text("本アプリケーションは顔文字への変換候補を表示するためにKaomojitoka to Google IME Dictionaryのデータを使用しています。")
                        FallbackLink("License", destination: "https://github.com/nikukyugamer/kaomojitoka-to-google-ime-dictionary/blob/master/LICENSE")
                        FallbackLink(
                            verbatim: "Kaomojitoka to Google IME Dictionary",
                            destination: "https://github.com/nikukyugamer/kaomojitoka-to-google-ime-dictionary"
                        )
                    }

                    Section {
                        Text(verbatim: "Kaomojic").font(.title).padding()
                        Text("本アプリケーションは顔文字への変換候補を表示するためにKaomojicのデータを使用しています。")
                        FallbackLink("License", destination: "https://github.com/mika-f/kaomojic/blob/develop/LICENSE")
                        FallbackLink(verbatim: "Kaomojic", destination: "https://github.com/mika-f/kaomojic")
                    }
                }

                Section {
                    Text(verbatim: "azooKey").font(.title).padding()
                    Text("本アプリケーションはazooKeyをもとに開発しています。")
                    Text(verbatim: "Copyright (c) 2020-2023 Keita Miwa (ensan).")
                    FallbackLink("License", destination: "https://github.com/azooKey/azooKey/blob/main/LICENSE")
                    FallbackLink(verbatim: "azooKey", destination: "https://github.com/azooKey/azooKey")
                }

                Section {
                    Text(verbatim: "CustardKit").font(.title).padding()
                    Text("キー配列を表すデータ形式として、azooKeyのオープンソースプロジェクトCustardKitを使用しています。")
                    FallbackLink("License", destination: "https://github.com/azooKey/CustardKit/blob/main/LICENSE")
                    FallbackLink(
                        verbatim: "CustardKit",
                        destination: "https://github.com/azooKey/CustardKit"
                    )
                }
                Section {
                    Text(verbatim: "AzooKeyKanaKanjiConverter").font(.title).padding()
                    Text("本アプリケーションはかな漢字変換エンジンとしてAzooKeyKanaKanjiConverterを使用しています。")
                    Text(verbatim: "Copyright (c) 2023 Miwa / Ensan")
                    FallbackLink("License", destination: "https://github.com/azooKey/AzooKeyKanaKanjiConverter/blob/main/LICENSE")
                    FallbackLink(verbatim: "AzooKeyKanaKanjiConverter", destination: "https://github.com/azooKey/AzooKeyKanaKanjiConverter")
                }
                Group {
                    Section {
                        Text(verbatim: "zenz").font(.title).padding()
                        Text("本アプリケーションはZenzaiのかな漢字変換モデルとしてzenzを使用しています。")
                        FallbackLink(verbatim: "CC BY-SA 4.0", destination: "https://creativecommons.org/licenses/by-sa/4.0/")
                        FallbackLink(verbatim: "zenz-v3.2-xsmall-gguf", destination: "https://huggingface.co/Miwa-Keita/zenz-v3.2-xsmall-gguf")
                        FallbackLink(verbatim: "zenz-v3.2-small", destination: "https://huggingface.co/Miwa-Keita/zenz-v3.2-small")
                        FallbackLink(verbatim: "genmai-90M", destination: "https://huggingface.co/subdiox/genmai-90M")
                        Text("zenz-v3.2-smallとgenmai-90Mは、2つの重みを混ぜて1つのモデルにしています。")
                    }
                    Section {
                        Text(verbatim: "llama.cpp").font(.title).padding()
                        Text("本アプリケーションはZenzaiのモデルを動かすためにllama.cppを使用しています。")
                        FallbackLink("License", destination: "https://github.com/azooKey/llama.cpp/blob/master/LICENSE")
                        FallbackLink(verbatim: "llama.cpp", destination: "https://github.com/azooKey/llama.cpp")
                    }
                }
                Group {
                    Section {
                        Text(verbatim: "Swift Algorithms").font(.title).padding()
                        Text("本アプリケーションはSwift Algorithmsを使用しています。")
                        FallbackLink(verbatim: "Apache License 2.0", destination: "https://github.com/apple/swift-algorithms/blob/main/LICENSE.txt")
                        FallbackLink(
                            verbatim: "Swift Algorithms",
                            destination: "https://github.com/apple/swift-algorithms"
                        )
                    }
                    Section {
                        Text(verbatim: "Swift Collections").font(.title).padding()
                        Text("本アプリケーションはSwift Collectionsを使用しています。")
                        FallbackLink(verbatim: "Apache License 2.0", destination: "https://github.com/apple/swift-collections/blob/main/LICENSE.txt")
                        FallbackLink(
                            verbatim: "Swift Collections",
                            destination: "https://github.com/apple/swift-collections"
                        )
                    }
                    Section {
                        Text(verbatim: "swift-tokenizers").font(.title).padding()
                        Text("本アプリケーションはswift-tokenizersを使用しています。")
                        FallbackLink(verbatim: "Apache License 2.0", destination: "https://github.com/ensan-hcl/swift-tokenizers/blob/main/LICENSE")
                        FallbackLink(verbatim: "swift-tokenizers", destination: "https://github.com/ensan-hcl/swift-tokenizers")
                    }
                    Section {
                        Text(verbatim: "Jinja").font(.title).padding()
                        Text("本アプリケーションはJinjaを使用しています。")
                        FallbackLink(verbatim: "Apache License 2.0", destination: "https://github.com/huggingface/swift-jinja/blob/main/LICENSE")
                        FallbackLink(verbatim: "Jinja", destination: "https://github.com/huggingface/swift-jinja")
                    }
                    Section {
                        Text(verbatim: "SwiftyMarisa").font(.title).padding()
                        Text("本アプリケーションはSwiftyMarisaを使用しています。")
                        FallbackLink("License", destination: "https://github.com/ensan-hcl/SwiftyMarisa/blob/master/LICENSE.md")
                        FallbackLink(verbatim: "SwiftyMarisa", destination: "https://github.com/ensan-hcl/SwiftyMarisa")
                    }
                }
            }
            Section {
                HStack {
                    FunnyAzooKeyIcon()
                    Spacer()
                    Text("KuzuKeyを使ってくれてありがとう！")
                }
            }
        }
        .multilineTextAlignment(.leading)
        .navigationTitle(Text("オープンソースソフトウェア"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct FunnyAzooKeyIcon: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            AzooKeyIcon(fontSize: 60)
        } else {
            AzooKeyIcon(fontSize: 60)
                .keyframeAnimator(initialValue: -10.0, repeating: true) { content, degrees in
                    content
                        .rotationEffect(Angle(degrees: degrees))
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(10, duration: 0.5)
                        CubicKeyframe(-10, duration: 0.5)
                    }
                }
        }
    }
}

#Preview {
    FunnyAzooKeyIcon()
}
