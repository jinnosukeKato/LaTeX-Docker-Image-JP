# 開発者向け情報

イメージそのものをビルド・変更する人向けの情報です。使い方は [README](../README.md) を参照してください。

## ローカルでのビルドとテスト

```sh
make build   # tex-env:latest をビルドする
make test    # test/ 以下の文書をホストユーザーでコンパイルし、PDF の生成と所有者を確認する
make size    # イメージサイズを表示する
make clean   # make test の生成物を削除する
make shell   # イメージ内のシェルに入る（ホストユーザーとして実行）
```

テストに使う文書は次の 2 つです。

- [test/main.tex](../test/main.tex): LuaLaTeX + biber。日本語・英語・数式を含む。
- [test/uplatex/main.tex](../test/uplatex/main.tex): 原稿側の `.latexmkrc` による上書き（upLaTeX + upbibtex）の確認用。
- [test/packages/main.tex](../test/packages/main.tex): 追加したパッケージ（tabularray、tcolorbox、pgfplots、svg など）の確認用。SVG のために `.latexmkrc` で `-shell-escape` を有効にしている。

## CI/CD

[.github/workflows/build.yml](../.github/workflows/build.yml) は、`main` への push と手動実行（workflow_dispatch）で動きます。

1. Buildx でビルドする（GitHub Actions のキャッシュ `type=gha` を使用）
2. `make test` でスモークテストを行う
3. テストが通ったら、`ghcr.io/jinnosukekato/latex-docker-image-jp` に `:latest` と `:sha-xxxxxxx` を push する

## パッケージの追加

[docker/texlive-packages.txt](../docker/texlive-packages.txt) にパッケージ名を追記して、再ビルドします。
ファイル名からパッケージ名を調べるには、`tlmgr search --global --file <ファイル名>.sty` を使います。

## 設計メモ

- **マルチステージビルド**: 公式イメージ `texlive/texlive:latest-small` の上で tlmgr によるパッケージの追加と削除を行い、`/usr/local/texlive` だけを `debian:trixie-slim` にコピーします。公式イメージには TeX と関係のない apt パッケージ（JRE、LLVM、GTK など）が 1.6GB 程度含まれていますが、それらを持ち込まずに済みます。
- **不要パッケージの削除**: tex4ht、CJK パッケージ用の中国語・韓国語フォント、`-dev` 版のフォーマットを削除しています（約 200MB）。ドキュメント、ソース、tlmgr のキャッシュも削除しています。
- **任意 UID での実行**: `HOME=/tmp`、`TEXMFVAR=/tmp/texmf-var`、`TEXMFCONFIG=/tmp/texmf-config` を設定しています。実行時に書き込みが発生するのは `/tmp` の下だけです。
- **フォントキャッシュ**: ビルド時に `luaotfload-tool --update --force` を実行したうえで、ウォームアップ用の文書（[docker/warmup.tex](../docker/warmup.tex)）をコンパイルします。これにより、原ノ味フォントなどの OpenType キャッシュと luatexja のキャッシュが `TEXMFSYSVAR` に生成されます。luaotfload のフォント名の索引は書き込み可能なキャッシュディレクトリからしか読まれないため、`TEXMFVAR` にも生成しています。test/main.tex の LuaLaTeX 1 回目の実行時間は、キャッシュが無い場合の約 9.2 秒から約 2.4 秒に短縮されます。`--tmpfs /tmp` などで `/tmp` が空でも動作し、その場合は索引だけが作り直されます（約 2.8 秒）。
- **biber**: biber は PAR で固められた実行ファイルで、起動のたびに約 120MB を展開します（約 4 秒）。`PAR_GLOBAL_TEMP=/opt/biber-cache` に展開先を固定してビルド時に展開しておくことで、起動を 1 秒未満にしています。展開済みのファイルはイメージ内で約 120MB を占めます。
- **SVG（Inkscape）**: svg パッケージは `\pdf@shellescape=1`（制限なしのシェルエスケープ）のときしか Inkscape を呼ばないため、`shell_escape_commands` に inkscape を足す方法は使えません。安全のため `-shell-escape` は既定では無効にし、SVG を使う原稿だけ `.latexmkrc` で有効にする方針です（[test/packages/.latexmkrc](../test/packages/.latexmkrc)）。Inkscape が SVG 内の文字を描く場合に備えて、原ノ味フォントを fontconfig に登録しています。Inkscape と依存パッケージで、イメージは約 290MB 増えます。
- **apt-get**: Dockerfile では `apt` ではなく `apt-get` を使います。`apt` は対話向けのコマンドで、スクリプトから実行すると「CLI が安定していない」という警告が出るためです（hadolint DL3027）。
- **イメージサイズ**: 約 1.29GB（圧縮時 354MB）です。ベースの `texlive/texlive:latest-small` は 2.24GB（圧縮時 600MB）です。
