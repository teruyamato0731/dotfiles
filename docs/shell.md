# Bash・zsh・fzf

Bash と zsh は共通のシェル関数・fzf 設定を使用します。mise が設定のリンクと `~/dotfiles/bin` の PATH 追加を管理します。

## Bash

mise は `.config/bash` を `~/.config/bash` にリンクし、管理ブロックを介して `~/.bashrc` から `~/.config/bash/dotfiles.bashrc` を読み込みます。

- mise を有効化。
- ghq パスを短縮し、Git のブランチ・状態を含むプロンプトを設定。
- fzf の Bash 統合と fd による補完を読み込む。
- `.config/shell/functions.sh` の共通関数とキーバインドを読み込む。

### 共通キーバインド

| キー | 操作 |
| --- | --- |
| Ctrl+O | `gcd`：ghq リポジトリ選択 |
| Ctrl+] | `git wsw`：worktree 選択 |
| Ctrl+X Ctrl+Y | `y`：Yazi の終了ディレクトリへ移動 |
| Ctrl+X Ctrl+G | `lg`：lazygit の最終リポジトリへ移動 |

Bash は bind -x、zsh は ZLE ウィジェットを使います。gcd・gg・y・lg は現在のシェルで移動できますが、git wsw は worktree を VS Code で開く外部コマンドであり、親シェルの cwd は変更しません。
zsh の設定・追加キーは [zsh](zsh.md) を参照してください。

旧配置の `~/.bashrc.custom` は自動削除されません。再インストールで既存の mise 管理ブロックを更新します。旧リンクは dotfiles 管理のものか確認し、独自設定をバックアップしてから必要に応じて整理してください。[移行手順（PR #60）](https://github.com/teruyamato0731/dotfiles/pull/60) を参照してください。

## コマンドライン編集

zsh の Ctrl+X Ctrl+E は VISUAL または EDITOR で入力バッファ（複数行も可）を編集します。保存して終了すると入力欄に戻り、Enter を押すまで実行しません。
Bash の emacs モードでは標準の Ctrl+X Ctrl+E のままであり、エディタが正常終了すると編集内容を実行します。

## 共通関数

- `gcd`：リポジトリの README を bat、ディレクトリツリーを eza でプレビュー。
- `gg`：GitHub のリポジトリを選択して ghq で取得し、現在のシェルでそのディレクトリに移動。[CLI の使い方](tools.md) 参照。
- `y`：一時 cwd ファイルを利用し、Yazi の終了ディレクトリに移動。[Yazi](yazi.md) 参照。
- `lg`：正常終了時に有効な最終ディレクトリがあれば移動。[lazygit](lazygit.md) 参照。
- WSL では BROWSER を Windows ブラウザに設定し、open を explorer.exe に委譲。

設定変更後は `exec bash` または `exec zsh` で新しいシェルを起動します。

## クリップボード操作

`clip`、`cliptee`、`clipfile`、`clippath` は `~/dotfiles/bin` の実行可能コマンドであり、Bash・zsh 共通で使用できます。

~~~bash
git diff | clip
clip < README.md
mise run check 2>&1 | cliptee
clipfile README.md
clipfile main.pdf abstract.pdf
clipfile build/*.pdf
clipfile .
clippath
clippath README.md
clippath .
clippath src/main.cpp
clippath main.pdf abstract.pdf
clippath src/*.cpp
~~~

| コマンド | 用途 |
| --- | --- |
| `clip` | 標準入力のコピー |
| `cliptee` | 標準入力の表示とコピー |
| `clipfile` | ファイル貼り付け用 URI のコピー |
| `clippath` | 絶対パスのテキストコピー |

`clip` は Wayland の環境変数（WAYLAND_DISPLAY、WAYLAND_SOCKET、XDG_SESSION_TYPE=wayland のいずれか）と wl-copy が利用可能なら、標準入力を UTF-8 テキストとして wl-copy に渡します。接続・コピーに失敗した場合はその終了コードを返し、OSC 52 へ切り替えてエラーを隠すことはしません。それ以外は GNU base64 で改行なしの Base64 に変換し、OSC 52 を制御端末（/dev/tty）に送ります。標準出力へ制御シーケンスは流しません。制御端末がなければ失敗します。

`cliptee` は標準出力へ入力を流しながら clip に渡し、tee とコピー処理の両方の終了状態を確認します。呼び出し元のシェル設定は変えません。上流のコマンドの失敗も検出したい場合は、呼び出し元で pipefail を有効にしてください。両コマンドは引数を受け取らず、特殊な MIME タイプや改行除去など wl-copy 固有の操作は wl-copy を直接利用します。

OSC 52 はターミナルが許可・対応している場合のみ機能します。送信の成功はコピーの受理を保証せず、最大サイズ・SSH・Dev Container・ターミナルマルチプレクサの設定などによって制限されます。OSC 52 の入力全体を Base64 化してから送るため、大容量データの転送には適しません。

`clipfile` は Bash と GNU realpath -e で全パスを厳密に解決し、絶対 file URI に変換してから CRLF 区切り（末尾も CRLF）の text/uri-list を wl-copy へ渡します。RFC 3986 の非予約文字とパス区切りのスラッシュ以外をバイト単位でパーセントエンコードします。空白・日本語・引用符・末尾改行・非 UTF-8 バイトも保持し、シンボリックリンクは解決します。Python や jq は使用しません。引数なし、不正なパス、依存ツール不足、Wayland 接続失敗はエラーです。ファイル内容は読み込まず、コピー・移動や実体の転送を行いません。貼り付け先が URI リストを受け付け、元のファイルにアクセスできる必要があります。

`clippath` は引数なしなら現在のディレクトリ、引数ありなら指定したパスを GNU `realpath -e --` で解決し、シンボリックリンクを解決した絶対パスをテキストとして `clip` に渡します。複数指定は引数順の LF 区切りで、末尾に区切りの改行は追加しません。空白、日本語、引用符、タブ、改行（ファイル名自体の末尾改行を含む）を保持します。空文字列・存在しないパスなどの解決失敗時はコピーせず、コピー失敗時は `clip` の終了状態を返します。正常時に標準出力はありません。Wayland・OSC 52 の条件と制限は `clip` と共通です。改行を含む名前も許す人間向けテキストであり、機械処理用の一意に分離できる形式ではありません。Dev Container や SSH では実行環境上の絶対パスであり、ホスト側のパスに変換されません。

host プロファイルに wl-clipboard を導入します。dev には導入しません。clipfile の OSC 52 フォールバック、X11 対応、コンテナからホストへのファイル転送は対象外です。Yazi での利用は [Yazi](yazi.md#ファイルをコピーする) を参照してください。

## fzf の統合

fd で候補を生成し、bat・eza でプレビューします。

| 変数 | 用途 |
| --- | --- |
| `FZF_DEFAULT_COMMAND` | fd による通常ファイル一覧（隠しファイルを含む、.git 除外） |
| `FZF_CTRL_T_COMMAND` | fd によるパス一覧（隠し項目を含む、.git 除外） |
| `FZF_ALT_C_COMMAND` | fd によるディレクトリ一覧（隠し項目を含む、.git 除外） |
| `FZF_DEFAULT_OPTS` | 高さ70%、reverse レイアウト、枠線 |
| `FZF_CTRL_T_OPTS` | ファイルは bat、ディレクトリは eza でプレビュー |
| `FZF_ALT_C_OPTS` | eza でディレクトリツリーを表示 |

`**` + Tab の fuzzy パス補完では cat・bat の候補だけを通常ファイルに限定します。
例：`cat src/**` + Tab は src 配下のファイルを検索します。
cd のディレクトリ補完、その他のパス補完、隠し項目、.git の除外、複数選択、エスケープは従来どおりです。fd の ignore 規則も適用されます。
Bash の COMP_WORDS、fzf v0.75.0 の zsh の cmd_word でコマンドを識別し、cat・bat に完全一致する場合に適用します（mise の cat エイリアスも cat または bat と認識された場合に対象）。絶対パスや独自ラッパーは対象外です。

通常の Tab、Ctrl+T、Alt+C はこの絞り込みの対象外です。
zsh の fzf-tab は通常補完メニュー、ファイル・ディレクトリ・cat/bat・変数値（`$`・`${`・export/unset）のプレビューを提供します。大文字小文字や区切り文字の柔軟なマッチングを利用できます。詳細は [zsh](zsh.md) を参照してください。

CLI ごとの操作は [ツール管理](tools.md) を参照してください。
