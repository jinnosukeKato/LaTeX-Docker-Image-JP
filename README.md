# LaTeX-Docker-Image-JP

日本語・英語の論文を LuaLaTeX で書くための TeX Live 環境を、Docker イメージ 1 つにまとめたものです。
ホストに TeX をインストールする必要はありません。CLI や VS Code（LaTeX Workshop）から `docker run --rm` で単発実行して使います。

- 既定のエンジンは **LuaLaTeX**（luatexja + 原ノ味フォント）です。国内学会のテンプレート向けに upLaTeX / pLaTeX + dvipdfmx も入っています。
- 文献処理は biber（biblatex）と upbibtex（`\bibliography`）です。latexmk が文書に合わせて自動で選びます。
- latexmk / chktex / latexindent / latexdiff / texcount を同梱しています。
- ホストユーザーの権限で実行するので、生成された PDF などのファイルはホストユーザーの所有になります。

## クイックスタート

### 1. イメージを用意する

GHCR から取得します（約 350MB のダウンロード）。

```sh
docker pull ghcr.io/<owner>/latex-docker-image-jp:latest
```

> `<owner>` はこのリポジトリの GitHub オーナー名です。イメージ名の後半は、リポジトリ名を小文字にしたものになります。
> パッケージが非公開の場合は、先に `docker login ghcr.io` が必要です（「トラブルシューティング」を参照）。

このリポジトリを clone してローカルでビルドすることもできます。この場合のイメージ名は `tex-env:latest` です。

```sh
make build
```

### 2. コンパイルする

原稿のディレクトリで次を実行すると、`main.pdf` が生成されます。

```sh
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD":"$PWD" -w "$PWD" \
  ghcr.io/<owner>/latex-docker-image-jp:latest latexmk main.tex
```

| オプション | 意味 |
| --- | --- |
| `--rm` | 実行が終わったらコンテナを削除する |
| `--user "$(id -u):$(id -g)"` | ホストユーザーとして実行する。付けないと生成物が root の所有になる |
| `-v "$PWD":"$PWD" -w "$PWD"` | 原稿のディレクトリをコンテナ内の同じパスにマウントし、そこで実行する。SyncTeX やエラーメッセージに出るパスがホスト側でもそのまま使える |

### 3. シェル関数を登録する（任意）

長いコマンドを毎回打たずに済むよう、シェル関数を定義しておくと便利です。

```sh
# ~/.bashrc や ~/.zshrc に追記する
texrun() {
  docker run --rm --user "$(id -u):$(id -g)" -v "$PWD":"$PWD" -w "$PWD" \
    ghcr.io/<owner>/latex-docker-image-jp:latest "$@"
}
```

以降の例では、この `texrun` を使います。

## よく使うコマンド

```sh
texrun latexmk main.tex              # PDF をビルドする（必要な回数だけ自動で再実行される）
texrun latexmk -c                    # 中間ファイルを削除する（PDF は残る）
texrun latexmk -C                    # PDF を含む生成物をすべて削除する
texrun chktex main.tex               # 書き方の誤りや注意点をチェックする
texrun latexindent -w main.tex       # 整形して上書きする（バックアップとして main.bak0 が残る）
texrun latexdiff old.tex new.tex > diff.tex   # 2 つの版の差分を示す .tex を作る
texrun texcount -inc main.tex        # 単語数を数える（\input / \include 先も含む）
```

`latexdiff` で作った `diff.tex` は、`texrun latexmk diff.tex` でそのまま PDF にできます。

## エンジンと文献処理

### 既定の動作

何も設定しなければ、LuaLaTeX でコンパイルします。文献処理は文書の書き方に応じて自動で選ばれます。

| 文書の書き方 | 使われるツール |
| --- | --- |
| `\usepackage{biblatex}` + `\printbibliography` | biber |
| `\bibliographystyle{...}` + `\bibliography{...}` | upbibtex（UTF-8 の日本語文献に対応。IEEEtran.bst などの英語用 .bst もそのまま使える） |

既定の設定はイメージ内の `/etc/latexmkrc`（このリポジトリの [config/latexmkrc](config/latexmkrc)）にあります。

### エンジンを切り替える

原稿のディレクトリに `.latexmkrc` を置くと、イメージ側の設定を上書きできます。

**upLaTeX**（電子情報通信学会 ieicej.cls など）

```perl
$pdf_mode = 3;   # uplatex -> dvipdfmx
```

**pLaTeX**（情報処理学会 ipsj.cls の和文原稿など）

```perl
$pdf_mode = 3;
$latex  = 'platex -synctex=1 -interaction=nonstopmode -file-line-error %O %S';
$bibtex = 'pbibtex %O %S';
```

**pdfLaTeX**（ACM の最終版提出 (TAPS) など、pdfLaTeX を指定された場合）

```perl
$pdf_mode = 1;
```

## VS Code（LaTeX Workshop）から使う

原稿リポジトリの `.vscode/settings.json` に、次のツールとレシピを追加します。`<owner>` は自分のイメージ名に合わせて書き換えてください。

```jsonc
{
  "latex-workshop.latex.tools": [
    {
      "name": "latexmk (docker)",
      "command": "sh",
      "args": [
        "-c",
        "exec docker run --rm --user \"$(id -u):$(id -g)\" -v \"$1\":\"$1\" -w \"$2\" ghcr.io/<owner>/latex-docker-image-jp:latest latexmk \"$3\"",
        "latexmk-docker",
        "%WORKSPACE_FOLDER%",
        "%DIR%",
        "%DOCFILE%"
      ]
    }
  ],
  "latex-workshop.latex.recipes": [
    { "name": "latexmk (docker)", "tools": ["latexmk (docker)"] }
  ]
}
```

- ワークスペース全体をマウントし、ルートの `.tex` があるディレクトリで実行します。
- SyncTeX（PDF とソースの相互ジャンプ）には LaTeX Workshop 内蔵の実装が使われます（`latex-workshop.synctex.synctexjs.enabled`、既定で有効）。ホストに TeX は要りません。
- LaTeX Workshop 組み込みの Docker 機能（`latex-workshop.docker.enabled`）は使わないでください。`--user` を付けずに実行するため、生成物が root の所有になります。

## 動作確認済みのテンプレート

テンプレートのクラスファイルはイメージに含まれていません。各学会のサイトから入手したファイルを原稿のディレクトリに置けば、そのままコンパイルできることを確認しています（TeX Live 2026、2026 年 12 月時点）。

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

## トラブルシューティング

### 生成されたファイルが root の所有になっている

`--user "$(id -u):$(id -g)"` を付けずに実行するとこうなります。
すでにできてしまったファイルは、同じイメージを `--user` なしで実行して削除できます。

```sh
docker run --rm -v "$PWD":"$PWD" -w "$PWD" ghcr.io/<owner>/latex-docker-image-jp:latest latexmk -C
```

### `File 'xxx.sty' not found` と表示される

イメージに含まれていないパッケージです。次のどちらかで対応します。

- その `.sty` ファイルを CTAN などから入手して、原稿のディレクトリに置く
- [docker/texlive-packages.txt](docker/texlive-packages.txt) にパッケージ名を追記して、イメージを再ビルドする（「開発者向け」を参照）

### 親ディレクトリのファイルが見つからない

コンテナから見えるのは、`-v` でマウントしたディレクトリの中だけです。
`../figures/` のように原稿ディレクトリの外を参照している場合は、上のディレクトリをマウントしてください。

```sh
docker run --rm --user "$(id -u):$(id -g)" -v "$HOME/papers":"$HOME/papers" -w "$PWD" \
  ghcr.io/<owner>/latex-docker-image-jp:latest latexmk main.tex
```

### `lltjp-array: patch FAILED (\@tabular 2)` と表示される

array パッケージの最新版（v2.7b）に、luatexja 側の修正がまだ追いついていないために出る警告です。コンパイル自体は成功します。
和文を含む表の細かな間隔に影響する可能性があります。luatexja が更新されたあとにイメージを再ビルドすれば解消する見込みです。

### GHCR から pull できない（`denied` / `unauthorized`）

GHCR のパッケージは、最初の push 時には非公開になっています。次のどちらかで対応します。

- GitHub のパッケージ設定（Package settings → Change visibility）で公開（public）にする
- `read:packages` 権限を持つ Personal Access Token を作り、`docker login ghcr.io -u <GitHub ユーザー名>` でログインしてから pull する

## 開発者向け

### ローカルでのビルドとテスト

```sh
make build   # tex-env:latest をビルドする
make test    # test/ 以下の文書をホストユーザーでコンパイルし、PDF の生成と所有者を確認する
make size    # イメージサイズを表示する
make clean   # make test の生成物を削除する
make shell   # イメージ内のシェルに入る（ホストユーザーとして実行）
```

テストに使う文書は次の 2 つです。

- [test/main.tex](test/main.tex): LuaLaTeX + biber。日本語・英語・数式を含む。
- [test/uplatex/main.tex](test/uplatex/main.tex): 原稿側の `.latexmkrc` による上書き（upLaTeX + upbibtex）の確認用。

### CI/CD

[.github/workflows/build.yml](.github/workflows/build.yml) は、`main` への push と手動実行（workflow_dispatch）で動きます。

1. Buildx でビルドする（GitHub Actions のキャッシュ `type=gha` を使用）
2. `make test` でスモークテストを行う
3. `ghcr.io/<owner>/<repo>:latest` と `:sha-xxxxxxx` を push する

### パッケージの追加

[docker/texlive-packages.txt](docker/texlive-packages.txt) にパッケージ名を追記して再ビルドします。
ファイル名からパッケージ名を調べるには `tlmgr search --global --file <ファイル名>.sty` を使います。

### 設計メモ

- **マルチステージビルド**: 公式イメージ `texlive/texlive:latest-small` の上で tlmgr によるパッケージの追加と削除を行い、`/usr/local/texlive` だけを `debian:trixie-slim` にコピーします。公式イメージには TeX と関係のない apt パッケージ（JRE、LLVM、GTK など）が 1.6GB 程度含まれていますが、それらを持ち込まずに済みます。
- **不要パッケージの削除**: tex4ht、CJK パッケージ用の中国語・韓国語フォント、`-dev` 版のフォーマットを削除しています（約 200MB）。ドキュメント、ソース、tlmgr のキャッシュも削除しています。
- **任意 UID での実行**: `HOME=/tmp`、`TEXMFVAR=/tmp/texmf-var`、`TEXMFCONFIG=/tmp/texmf-config` を設定しています。実行時に書き込みが発生するのは `/tmp` の下だけです。
- **フォントキャッシュ**: ビルド時に `luaotfload-tool --update --force` を実行したうえで、ウォームアップ用の文書（[docker/warmup.tex](docker/warmup.tex)）をコンパイルします。これにより、原ノ味フォントなどの OpenType キャッシュと luatexja のキャッシュが `TEXMFSYSVAR` に生成されます。luaotfload のフォント名の索引は書き込み可能なキャッシュディレクトリからしか読まれないため、`TEXMFVAR` にも生成しています。test/main.tex の LuaLaTeX 1 回目の実行時間は、キャッシュが無い場合の約 9.2 秒から約 2.4 秒に短縮されます。`--tmpfs /tmp` などで `/tmp` が空でも動作し、その場合は索引だけが作り直されます（約 2.8 秒）。
- **biber**: biber は PAR で固められた実行ファイルで、起動のたびに約 120MB を展開します（約 4 秒）。`PAR_GLOBAL_TEMP=/opt/biber-cache` に展開先を固定してビルド時に展開しておくことで、起動を 1 秒未満にしています。展開済みのファイルはイメージ内で約 120MB を占めます。
- **イメージサイズ**: 約 1.29GB（圧縮時 354MB）です。ベースの `texlive/texlive:latest-small` は 2.24GB（圧縮時 600MB）です。
