# ツール管理・CLI の使い方

インストーラは Ubuntu の基本パッケージを導入し、mise で開発ツールを管理します。
共有設定は `.config/mise/config.toml` にあり、dev・host の両プロファイルで利用します。host は物理ホスト用のフォント・tio・WezTerm・wl-clipboard を追加します。

## bootstrap とプロファイル

既存環境に設定・ツールを再適用する場合は適切なプロファイルを選びます。初回はリポジトリ側の設定を確認し、必要に応じて `mise trust "$HOME/dotfiles/mise.toml"`（host は `mise.host.toml` も）を実行してください。

~~~bash
mise -C "$HOME/dotfiles" -E dev bootstrap
mise -C "$HOME/dotfiles" -E host bootstrap
~~~

dev は共有設定、host は追加で `config.host.toml` と `mise.host.toml` を読み込みます。組み込みの bootstrap は宣言的リソースの適用後、選択された bootstrap タスクを実行します。

共通ツール・設定は従来どおりグローバルですが、dotfiles 専用タスクはリポジトリルートの `mise.toml`、`mise.host.toml`、`.mise/tasks/` に分離しています。他のリポジトリのタスク一覧や補完には現れません。既存環境でも dotfiles を更新すれば、管理済みの mise 設定はシンボリックリンクを通じて切り替わります。手動タスクは `mise -C "$HOME/dotfiles" run ...` で実行します。

パッケージ・ツール・dotfiles の導入後、追加構築タスクのみを再実行するには次を使います。

~~~bash
mise -C "$HOME/dotfiles" run bootstrap:dev
mise -C "$HOME/dotfiles" run bootstrap:host
~~~

host タスクは dev に依存し、フォント・tio・WezTerm を追加します。wl-clipboard は host の宣言的パッケージとして導入されます。直接実行しても host 設定の選択や宣言的リソースの適用は行いません。

## 個人設定

インストール後は新しいシェルで手動実行します。

~~~bash
mise -C "$HOME/dotfiles" run setup
~~~

共有 Git 設定の include と必要な GitHub 認証を行う対話タスクです。
インストーラ、bootstrap、Docker ビルド、Dev Container 作成時には自動実行しません。[Git](git.md) を参照してください。

## ツールの構成

| 分類 | ツール |
| --- | --- |
| Ubuntu 基本パッケージ | bash-completion、zsh、git、curl、gpg、file、unzip、7zip、tree、htop、jq |
| クリップボード（mise bootstrap 経由の APT） | wl-clipboard（host のみ） |
| C/C++（mise bootstrap 経由の APT） | build-essential、cmake、libgtest-dev、ccache、clangd-22、clang-format-22 |
| ファイル・テキスト | eza、bat、ripgrep（rg）、fd、bottom（btm）、jq |
| GitHub・リポジトリ | gh、ghq、delta、lazygit、act、fzf |
| 開発 | mise、uv、edit、Neovim、Codex、ty、Ruff、Tombi、Tree-sitter CLI、Starship、usage |
| ファイル管理 | Yazi |

C/C++ は共有設定の `[bootstrap.packages]` で宣言し、APT で導入します。clangd・clang-format は LLVM 22 系を指定し、パッチバージョンは Ubuntu のリポジトリに従います。latest は不足パッケージの導入用であり、通常の bootstrap は全パッケージの一括更新を行いません。
コンパイラ・ビルド・ライブラリ・フォーマットの個別要件は各プロジェクトで管理します。

~~~bash
mise -C "$HOME" bootstrap packages apply --manager apt --yes
mise -C "$HOME" bootstrap packages status --missing
clangd-22 --version
clang-format-22 --version
~~~

mise 管理ツールのバージョンは設定で固定します。 `mise ls` で有効なバージョンを、`mise which COMMAND` で実体を確認できます。
Tombi は TOML の独立ツールとしても `tombi lint file.toml`、`tombi format --check file.toml` で利用できます。[Neovim](nvim.md) 参照。

## VS Code

ワークスペース推奨拡張機能（`.vscode/extensions.json`）と Dev Container 内で導入する拡張機能（`.devcontainer/devcontainer.json`）は用途別に管理します。

| 拡張機能 ID | 推奨 | コンテナ内自動導入 |
| --- | --- | --- |
| tombi-toml.tombi | ○ | ○ |
| timonwong.shellcheck | ○ | ○ |
| yzhang.markdown-all-in-one | ○ | ○ |
| ms-vscode-remote.remote-containers | ○ | — |
| docker.docker | ○ | — |

既に導入済みの拡張機能は削除しません。利用方法は [README](../README.md#dockerdev-container-での利用) を参照してください。

## シェルエイリアス

Bash・zsh 共通で使用できます。

| エイリアス | 展開 | 用途 |
| --- | --- | --- |
| ls | `eza --group-directories-first --icons` | ディレクトリ優先の一覧 |
| ll | `ls -l --git` | Git 状態付き詳細一覧 |
| la | `ls -la --git` | 隠し項目を含む詳細一覧 |
| lt | `ls -l --tree --git` | ツリーと Git 状態 |
| grep | `grep --color=auto` | 色付き検索 |
| cat | `bat --paging=never` | ページャなしの構文強調表示 |

EDITOR・VISUAL は edit、Git のエディタは code --wait です。[Git](git.md)・[Neovim](nvim.md) 参照。

## リポジトリ操作・検索

| シェル関数 | 操作 |
| --- | --- |
| `gcd [QUERY]` | ghq リポジトリを fzf で選択し移動。選択画面の Ctrl+O で VS Code を開く（.code-workspace があれば優先） |
| `y [ARGS...]` | Yazi を起動し終了ディレクトリへ移動 |
| `lg [ARGS...]` | lazygit を起動し正常終了時の最終リポジトリへ移動 |

共通関数は `.config/shell/functions.sh` から読み込みます。[Bash・zsh・fzf](shell.md)・[Yazi](yazi.md)・[lazygit](lazygit.md) 参照。

### ~/dotfiles/bin のコマンド

| コマンド | 操作 |
| --- | --- |
| `gg [--all] [QUERY]` | 更新日時順の最新100件を検索・cloneし移動（`--all` で全ページ、事前認証が必要）。Ctrl+R で詳細・README を閲覧 |
| `gsw [QUERY]` | ローカル・origin のブランチの切替（同名ならローカル優先、origin のみなら追跡ブランチ作成）。Ctrl+Q で入力名の新規ブランチ作成 |
| `git wsw [QUERY]` | origin を fetch し、シンボリック参照・名前に archive/wip を含むブランチを除いて選択。隣接 worktree を作成・再利用して VS Code で開く（親シェルの cwd は維持） |
| `rgf [QUERY...]` | ripgrep で対話検索し bat でプレビュー。Ctrl+O で該当行を VS Code で開く |
| `clip` | 標準入力を Wayland または OSC 52 でコピー |
| `cliptee` | 標準入力の表示とコピー（Wayland または OSC 52） |
| `clipfile PATH [PATH ...]` | Wayland でファイル貼り付け用 URI をコピー |
| `clippath [PATH ...]` | 絶対パスのテキストコピー（Wayland または OSC 52、引数なしは現在のディレクトリ） |
| `bathelp COMMAND [ARG...]` | ヘルプ出力を bat で表示 |
| `batdiff` | 現在の Git 差分を bat で表示 |
| `cab USERNAME` | GitHub ユーザーの Co-Authored-By を生成 |

`gg`・`gg QUERY` は `/user/repos` の更新日時順の最新100件を取得します。`gg --all`・`gg --all QUERY` は全ページ（1ページ100件）を取得するため、件数によって一覧取得に時間がかかります。先に fzf を起動し、取得中は検索文字列を入力できます。全ページの取得が成功してから入力済みの検索文字列に対応する候補を表示します。候補が1件でも自動選択しません。取得途中でも Esc / Ctrl+C で中止できます。通常のプレビューでは取得済みのリポジトリ情報（完全名、説明、公開範囲、言語、既定ブランチ、更新日時、スター数、アーカイブ状態）のみを表示し、カーソル移動に伴う追加 API 通信は行いません。Ctrl+R を押したときだけ `gh repo view` で詳細・README を取得し、bat の Markdown ハイライトを使って fzf のプレビュー領域に表示します（追加通信あり）。Shift+↑ / Shift+↓ またはプレビュー上のマウスホイールでスクロールできます。別の候補へ移動すると取得済みメタデータの表示に戻ります。取得失敗時の診断もプレビュー領域に表示します。ページャは起動しません。Enter で確定した場合のみ ghq get により clone し、既に取得済みの場合を含めて Bash・zsh の現在のシェルで取得先へ移動します。Esc・一覧取得失敗時は clone せず、clone 失敗時も移動しません。永続キャッシュは使用しません。

`rgf` は現在のディレクトリ以下を正規表現で対話検索します。引数は空白で連結して初期クエリとし、引数なしでは空の検索画面を開きます。空クエリでは ripgrep を実行しません。smart-case、隠しファイル検索、`.git`・`build`・`install`・`.venv`・`node_modules`・`Debug`・`Release` の除外を維持し、入力変更後は0.1秒待って再検索します。マッチなしは正常な空一覧、不正な正規表現等は検索失敗として fzf に通知し、クエリを修正すると再検索できます。

候補は ripgrep の JSON match イベントから生成し、ファイル名・行番号・最初の一致の列番号・検索結果を表示します。ファイル名と行番号を色分けし、タブ・改行・引用符・制御文字を表示用にエスケープします（元のパスは保持）。UTF-8 で表現できないパスや行は Base64 表記になります。従来の一致文字列そのものの着色は行いません。検索結果は逐次反映されるため、ファイル読み取り等のエラーの前に得られた正当な一致が残る場合があります。

プレビューは bat で該当行を強調し、プレビュー領域の幅に合わせて折り返します。端末のリサイズや Ctrl+/ による表示切替時にも再描画します。Ctrl+/ で表示切替、Alt+↑ / Alt+↓ または Shift+↑ / Shift+↓ でスクロールできます。Ctrl+O で VS Code を開きます。通常は行・列を指定し、パスにコロンが含まれる場合は `--goto` の曖昧性を避けてファイルのみ開きます。列番号は ripgrep のバイト単位の位置であり、マルチバイト文字を含む行では VS Code の列位置と異なる場合があります。

fzf の選択画面は reverse レイアウトとプレビューを利用します。ブランチ選択・追跡ブランチ作成の詳細は [Git](git.md#ブランチ切替)・[worktree](git.md#worktree) を参照してください。

クリップボードコマンドの使い方と制約は [Bash・zsh・fzf](shell.md#クリップボード操作) を参照してください。wl-clipboard は `config.host.toml` の `[bootstrap.packages]` で管理します。URI 生成と絶対パス解決には Bash と GNU coreutils を使用し、Python や追加パッケージは不要です。`clippath` は `clippath README.md` や `clippath main.pdf abstract.pdf` のように使用し、全パスの解決後に LF 区切り（末尾区切りなし）で `clip` に渡します。Dev Container・SSH では実行環境上のパスをコピーし、ホスト側のパスへ変換しません。

## act（GitHub Actions のローカル実行）

mise で act 本体と `~/.config/act/actrc`（リポジトリ内の `.config/act/actrc`）を dev・host 共通で管理します。gh-act 拡張は不要です。実行には Docker が必要です。

対応するランナーラベルは `ubuntu-latest`、`ubuntu-26.04`、`ubuntu-24.04`、`ubuntu-22.04` で、それぞれ `ghcr.io/catthehacker/ubuntu:act-*` の対応イメージを使用します。GitHub Actions の実ランナーと完全に同一の環境ではありません。

プロジェクトのルートで実行します。

~~~bash
act -l                 # 実行可能なジョブを確認
act pull_request       # pull_request イベントのジョブを実行
act -j JOB_ID          # ジョブを指定
act -n pull_request    # dry-run
~~~

プロジェクト固有の設定はルートの `.actrc` に追加できます（act の許可するオプションの範囲内）。公開・デプロイなどの副作用があるジョブを意図せず実行しないよう、実行前に対象ジョブと workflow の内容を確認してください。

## その他のツール

- gh：GitHub 操作・認証。
- ghq list / ghq get：リポジトリ管理。
- btm：対話型リソースモニタ。
- uv：Python 環境・パッケージ実行。
- yazi / y：ファイル管理。

[WezTerm](wezterm.md) には端末・Docker の連携設定を記載しています。
