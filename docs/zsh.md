# zsh の設定

設定は `.config/zsh` に分割して配置します。mise はこのディレクトリを `~/.config/zsh` に、リポジトリの `.config/zsh/.zshenv` を `~/.zshenv` にリンクします。

## 起動順序

| ファイル | 役割 |
| --- | --- |
| `~/.zshenv` | ZDOTDIR を XDG の zsh 設定ディレクトリに設定し、Ubuntu のグローバル compinit を無効化 |
| `~/.config/zsh/.zprofile` | ログインシェルで ~/.local/bin を追加し mise を有効化 |
| `~/.config/zsh/.zshrc` | zshrc.d の *.zsh を名前順に読み込む |

対話シェルの関心事を分割し、設定の管理元を一元化しています。

## 対話シェルのモジュール

| ファイル | 役割 |
| --- | --- |
| `10-history.zsh` | XDG state に履歴を保存・共有、重複を抑制、10,000件保持 |
| `20-completion.zsh` | mise 生成の補完、compinit、柔軟なマッチング、fzf-tab プレビュー |
| `30-zle.zsh` | emacs 編集、履歴検索、単語移動・削除 |
| `40-environment.zsh` | ~/.local/bin の追加、mise の有効化 |
| `50-integrations.zsh` | fzf、fzf-tab、共通シェル関数 |
| `60-keybindings.zsh` | リポジトリ・worktree・Yazi・lazygit・外部エディタのウィジェット |
| `80-prompt.zsh` | Starship の起動（導入済みの場合） |
| `85-wezterm.zsh` | ディレクトリ変更時・プロンプト表示時の WezTerm コンテキスト通知 |
| `90-plugins.zsh` | autosuggestions、最後に syntax highlighting を読み込む |

プラグインのリポジトリとリビジョンは `.config/mise/config.toml` で固定し bootstrap で導入します。

## WezTerm へのプロジェクト名通知

WezTerm の対話 zsh では chpwd・precmd フックから、Git worktree のルート名（Git 管理外なら現在のディレクトリ名）を通知します。PWD が変化した場合だけ計算し、Base64 化した値を OSC 1337 の `dotfiles_tab_context` として送信します。標準出力が端末でない場合は送信しません。ZLE 内でのディレクトリ変更も標準出力が端末であれば直ちに反映されます。外部アプリの実行中も端末が最後の値を保持します。Starship・プロンプト・ZLE・OSC 7 は変更しません。
表示規則は [WezTerm のタブタイトル](wezterm.md#プロジェクト中心のタブタイトル) を参照してください。

## キーバインド

| キー | 操作 |
| --- | --- |
| Ctrl+O | gcd |
| Ctrl+] | git wsw |
| Ctrl+X Ctrl+Y | Yazi を起動し最終ディレクトリへ移動 |
| Ctrl+X Ctrl+G | lazygit を起動し正常終了時の最終リポジトリへ移動 |
| Ctrl+X Ctrl+E | VISUAL / EDITOR で入力バッファを編集し、実行せず戻る |
| Up / Down | 入力中の文字列に一致する履歴の検索 |
| Ctrl+W | 前の単語を削除 |
| Alt+D | 次の単語を削除 |
| Ctrl+Left / Ctrl+Right | 単語単位で移動 |

ウィジェット終了後はプロンプトを再描画します。git wsw は VS Code を開く外部コマンドであり、親シェルの cwd を変更しません。
標準の edit-command-line は複数行にも対応します。保存・終了後、Enter を押して実行します。既定エディタは edit です。Bash との差異は [シェル](shell.md#コマンドライン編集) を参照してください。

## 補完と履歴

bootstrap で生成した補完ファイルは既定で `~/.local/share/zsh/site-functions` に保存します。
大文字小文字を柔軟に照合し、ドット・アンダースコア・ハイフンなどの区切りを考慮します。
fzf-tab は bat でファイル、eza でディレクトリ、`$`・`${` による変数参照の補完と export/unset の補完で変数値をプレビューします。変数参照の補完はコマンドに依存しません。認証トークンなどの機密値も表示され得るため、画面共有時などは注意してください。`[` / `]` で補完グループを切り替えます。

### mise の補完プレビュー

通常の Tab を使用します。ツール名では `mise tool` の情報、バージョン候補では導入済み・有効・要求バージョンとの完全一致を下部の3項目で表示します。未チェックは完全一致しないことを表し、リモートの解決失敗を意味しません。候補切替時にもメタデータと状態行の位置を維持します。latest などのエイリアスやプレフィックスは解決しません。

registry の短縮名（例：fzf）にローカルのバージョン情報がない場合、対応する明示的な backend（例：aqua:junegunn/fzf）も確認します。その場合は `Explicit backend: <name>` を状態行またはメタデータの下に表示し、状態はその backend の識別子に対するものです。mise は両者を別に管理できます。

`mise ls-remote <Tab>`、`mise use -g <Tab>`、`mise use fzf@<Tab>`、`mise <Tab>`、`mise tasks <Tab>`、`mise run <Tab>` を試してください。認識したコマンドはヘルプ、タスクは定義を表示します（トップレベルのタスク補完も含む）。
コマンドの認識には `mise help <command path>` と親コマンドのヘルプの比較を利用します。未知の名前は親と同じヘルプになります。静的な組み込みコマンド一覧や生成済みメタデータキャッシュは持たず、mise 本来のヘルプ色を利用します。ツール・明示的なタスク引数はこの比較を省略します。
タスクのプレビューは `mise tasks info` を利用し、タスクに --help を渡して実行することはありません。オプション・設定・未知の文脈では補完説明へ、ファイル候補では bat/eza へフォールバックします。入力したコマンドラインは再実行しません。

プレビューでは mise のオフラインモード、自動インストール・自己更新・upgrade 時の削除の無効化、利用可能なら短いタイムアウト、標準入力なしを使用します。Git のネットワーク転送と実験的なリモート Git タスク取得も無効化します。情報がなければ補完説明へ戻ります。通常の補完自体は変更せず、必要に応じてリモートの候補を取得します。プレビューでもプロジェクト設定やローカルキャッシュを読む場合があります。

現在のシェルで mise のプレビューのみ無効化するには：

~~~zsh
zstyle -d ':fzf-tab:complete:mise:*' fzf-preview
~~~

履歴は既定で `~/.local/state/zsh/history`、XDG_STATE_HOME 指定時はその配下に保存します。
補完キャッシュが古い場合はシェルを終了し、既定の `~/.cache/zsh/zcompdump`（XDG_CACHE_HOME 指定時はその配下）を削除して新しい zsh を起動してください。
