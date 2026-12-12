# リファレンス

[README](../README.md) の「はじめかた」より詳しい情報をまとめています。

## 入っているもの

- エンジン: LuaLaTeX（既定）、upLaTeX、pLaTeX、pdfLaTeX、XeLaTeX
- 日本語: luatexja、原ノ味フォント、jlreq、jsclasses、bxjscls など
- 文献処理: biber（biblatex）、upbibtex、pbibtex、bibtex
- 比較的新しいパッケージ: tabularray、nicematrix、tcolorbox、pgfplots、circuitikz、tikz-cd、zref-clever、piton（LuaLaTeX 用のコードハイライト）、algpseudocodex、fontawesome7、orcidlink、todonotes など
- ツール: latexmk、chktex、latexindent、latexdiff、texcount
- EPS 形式の図: ghostscript で自動的に PDF に変換される
- SVG 形式の図: svg パッケージ + Inkscape（原稿側で `-shell-escape` の有効化が必要。README の「SVG の図を使うとき」を参照）

追加したパッケージの一覧は [docker/texlive-packages.txt](../docker/texlive-packages.txt) にあります。

## `docker run` のオプション

`texrun` は次のコマンドの省略形です。

```sh
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD":"$PWD" -w "$PWD" \
  ghcr.io/jinnosukekato/latex-docker-image-jp:latest <コマンド>
```

| オプション | 意味 |
| --- | --- |
| `--rm` | 実行が終わったらコンテナを削除する |
| `--user "$(id -u):$(id -g)"` | ホストユーザーとして実行する。付けないと、生成されたファイルが root の所有になる |
| `-v "$PWD":"$PWD"` | 今いるフォルダを、コンテナ内の同じパスにマウントする。SyncTeX やエラーメッセージに出るパスがホスト側でもそのまま使える |
| `-w "$PWD"` | そのフォルダでコマンドを実行する |

## latexmk の既定の設定

イメージには [config/latexmkrc](../config/latexmkrc) が `/etc/latexmkrc` として入っています。

| 項目 | 既定値 |
| --- | --- |
| エンジン | LuaLaTeX（`$pdf_mode = 4`） |
| エンジンのオプション | `-synctex=1 -interaction=nonstopmode -file-line-error` |
| `$pdf_mode = 3` のとき | uplatex → dvipdfmx |

文献処理のツールは、文書の書き方に応じて自動で選ばれます。

| 文書の書き方 | 使われるツール |
| --- | --- |
| `\usepackage{biblatex}` + `\printbibliography` | biber |
| `\bibliographystyle{...}` + `\bibliography{...}` | upbibtex（UTF-8 の日本語文献に対応。IEEEtran.bst などの英語用 .bst もそのまま使える） |

## エンジンの切り替え

原稿のフォルダに `.latexmkrc` を置くと、イメージ側の設定を上書きできます。
latexmk は `/etc/latexmkrc` → `~/.latexmkrc` → 原稿のフォルダの `latexmkrc` / `.latexmkrc` の順に読み込み、後から読んだものが優先されます。

| エンジン | `.latexmkrc` の内容 | 主な用途 |
| --- | --- | --- |
| upLaTeX | `$pdf_mode = 3;` | 電子情報通信学会（ieicej.cls） |
| pLaTeX | 下記 | 情報処理学会（ipsj.cls）の和文原稿 |
| pdfLaTeX | `$pdf_mode = 1;` | ACM の最終版提出（TAPS）など、pdfLaTeX が指定されている場合 |

pLaTeX の場合は、次の 3 行を書きます。

```perl
$pdf_mode = 3;
$latex  = 'platex -synctex=1 -interaction=nonstopmode -file-line-error %O %S';
$bibtex = 'pbibtex %O %S';
```

## 動作確認済みのテンプレート

テンプレートのクラスファイルはイメージに入っていません。各学会のサイトから入手したファイルを原稿のフォルダに置けば、そのままコンパイルできることを確認しています（TeX Live 2026、2026 年 12 月時点）。

| テンプレート | 確認した文書 | エンジン |
| --- | --- | --- |
| IEEEtran | bare_conf / bare_jrnl、cite + IEEEtran.bst + EPS 図 + algorithmic | LuaLaTeX |
| acmart | sigconf、acmsmall（BibTeX）、sigconf-biblatex（biber） | LuaLaTeX / pdfLaTeX |
| llncs | splncs04.bst | LuaLaTeX |
| elsarticle | elsarticle-template-num + elsarticle-num.bst | LuaLaTeX |
| revtex4-2 | aps / prl + apsrev4-2.bst（クラスは TeX Live に含まれている） | LuaLaTeX |
| ipsj.cls v4.1（情報処理学会） | 和文: jsample / tech-jsample | pLaTeX |
| 同上 | 英文: esample | upLaTeX |
| ieicej.cls v3.4a（電子情報通信学会） | template / tecrep（公式に LuaLaTeX 非対応） | upLaTeX |
| ltjsarticle / jlreq / bxjsarticle | upbibtex + jplain.bst、biblatex + biber | LuaLaTeX |

## VS Code（LaTeX Workshop）の補足

- README の設定では、ワークスペース全体をマウントし、ルートの `.tex` があるフォルダで latexmk を実行します。ワークスペース内であれば、`../` で別のフォルダを参照できます。
- SyncTeX（PDF とソースの相互ジャンプ）には、LaTeX Workshop 内蔵の実装が使われます（`latex-workshop.synctex.synctexjs.enabled`、既定で有効）。ホストに TeX は要りません。
- LaTeX Workshop 組み込みの Docker 機能（`latex-workshop.docker.enabled`）は使わないでください。`--user` を付けずに実行するため、生成されたファイルが root の所有になります。

## 既知の問題

- **`lltjp-array: patch FAILED (\@tabular 2)`**: array パッケージの最新版（v2.7b）に、luatexja 側の修正がまだ追いついていないために出る警告です。コンパイルは成功しますが、和文を含む表の細かな間隔に影響する可能性があります。luatexja が更新されたあとにイメージを再ビルドすれば解消する見込みです。
