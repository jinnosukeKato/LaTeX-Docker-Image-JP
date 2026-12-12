# LaTeX-Docker-Image-JP

Docker さえあれば、TeX をインストールしなくても日本語・英語の論文を PDF にできる環境です。
LuaLaTeX（日本語は原ノ味フォント）を中心に、論文でよく使うパッケージとツールが入っています。

## 必要なもの

- Docker（Linux、macOS、Windows の WSL2）

> イメージは x86_64（amd64）向けです。Apple Silicon の Mac では Docker Desktop のエミュレーションで動く見込みですが、動作は確認しておらず、速度も落ちます。

## はじめかた

### 1. イメージをダウンロードする

```sh
docker pull ghcr.io/jinnosukekato/latex-docker-image-jp:latest
```

### 2. `texrun` コマンドを登録する

`~/.bashrc`（zsh の場合は `~/.zshrc`）の末尾に次の内容を追記し、ターミナルを開き直します。

```sh
texrun() {
  docker run --rm --user "$(id -u):$(id -g)" -v "$PWD":"$PWD" -w "$PWD" \
    ghcr.io/jinnosukekato/latex-docker-image-jp:latest "$@"
}
```

これで `texrun <コマンド>` と打つと、今いるフォルダの中で TeX のコマンドを実行できるようになります。

### 3. PDF を作ってみる

空のフォルダを作り、次の内容で `main.tex` を保存します。

```latex
\documentclass{ltjsarticle}
\begin{document}
こんにちは、\LaTeX！ $E = mc^2$
\end{document}
```

そのフォルダで次を実行すると、`main.pdf` ができます。

```sh
texrun latexmk main.tex
```

手元の原稿でも同じです。原稿のフォルダに移動して、`texrun latexmk <ファイル名>.tex` を実行してください。

## VS Code で使う

保存するたびに自動で PDF を作るには、次のように設定します。

1. VS Code に拡張機能 **LaTeX Workshop** をインストールする
2. 原稿のフォルダを VS Code で開く（ファイル → フォルダーを開く）
3. 原稿のフォルダに `.vscode/settings.json` を作り、次の内容を貼り付ける

```json
{
  "latex-workshop.latex.tools": [
    {
      "name": "latexmk (docker)",
      "command": "sh",
      "args": [
        "-c",
        "exec docker run --rm --user \"$(id -u):$(id -g)\" -v \"$1\":\"$1\" -w \"$2\" ghcr.io/jinnosukekato/latex-docker-image-jp:latest latexmk \"$3\"",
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

あとは `.tex` ファイルを保存すると自動でビルドされます。
PDF は `Ctrl+Alt+V`（Mac では `Cmd+Option+V`）で VS Code の中に表示できます。

## よく使うコマンド

| やりたいこと | コマンド |
| --- | --- |
| PDF を作る | `texrun latexmk main.tex` |
| 中間ファイルを消す（PDF は残す） | `texrun latexmk -c` |
| PDF も含めて生成物をすべて消す | `texrun latexmk -C` |
| 書き方の誤りをチェックする | `texrun chktex main.tex` |
| ソースを整形する | `texrun latexindent -w main.tex` |
| 2 つの版の差分を示す PDF を作る | `texrun latexdiff old.tex new.tex > diff.tex` のあと `texrun latexmk diff.tex` |
| 単語数を数える | `texrun texcount main.tex` |

## 学会のテンプレートを使うとき

IEEE（IEEEtran）、ACM（acmart）、Springer（llncs）、Elsevier（elsarticle）、APS（revtex）などは、テンプレートのファイル一式を原稿と同じフォルダに置けば、そのままコンパイルできます。

upLaTeX や pLaTeX が必要なテンプレートでは、原稿のフォルダに `.latexmkrc` という名前のファイルを作り、次の内容を書きます。

**電子情報通信学会（ieicej.cls）など、upLaTeX のテンプレート**

```perl
$pdf_mode = 3;
```

**情報処理学会（ipsj.cls）の和文原稿など、pLaTeX のテンプレート**

```perl
$pdf_mode = 3;
$latex  = 'platex -synctex=1 -interaction=nonstopmode -file-line-error %O %S';
$bibtex = 'pbibtex %O %S';
```

## SVG の図を使うとき

`\usepackage{svg}` と `\includesvg{図のファイル名}` で、SVG をそのまま貼れます。
コンパイル中に Inkscape で PDF に変換するため、原稿のフォルダの `.latexmkrc` に次の 1 行を書いてください。

```perl
push @extra_lualatex_options, '-shell-escape';
```

この設定を書くと、その原稿の `.tex` からコンテナ内で任意のコマンドを実行できるようになります。信頼できる原稿でだけ使ってください（既定では無効です）。
変換結果は `svg-inkscape/` フォルダに保存されます。

## 困ったとき

**PDF などのファイルが root の所有になってしまった**
`--user` を付けずに `docker run` すると起こります。`texrun` を使えば起こりません。
できてしまったファイルは、次のコマンドで消せます。

```sh
docker run --rm -v "$PWD":"$PWD" -w "$PWD" ghcr.io/jinnosukekato/latex-docker-image-jp:latest latexmk -C
```

**`File 'xxx.sty' not found` と表示される**
そのパッケージはイメージに入っていません。`xxx.sty` を CTAN などから入手して、原稿のフォルダに置いてください。

**`../figures/` など、原稿フォルダの外のファイルが見つからない**
`texrun` から見えるのは、今いるフォルダの中だけです。1 つ上のフォルダに移動し、`-cd` を付けて実行してください。

```sh
cd ..
texrun latexmk -cd paper/main.tex
```

**`lltjp-array: patch FAILED` と表示される**
気にしなくて大丈夫です。luatexja の更新待ちで出ている警告で、PDF は正常に作られます。

## もっと詳しく

- [docs/reference.md](docs/reference.md): 既定の設定、エンジンの切り替え、動作確認済みのテンプレートなど
- [docs/development.md](docs/development.md): イメージのビルド、テスト、パッケージの追加など（イメージを保守する人向け）
