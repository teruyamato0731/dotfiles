# lazygit

以下のいずれかで起動します。

~~~bash
lazygit
lg
~~~

lg は Bash・zsh 共通関数で、引数を lazygit に渡します。直接起動と異なり、終了時に現在のシェルの cwd を変更できます。アプリ内の標準ヘルプは ? です。

## ディレクトリ移動と終了

対話シェルから lg または Ctrl+X Ctrl+G で起動します。リポジトリや worktree を切り替えた後、q で終了すると最終リポジトリへ移動します。Q（Shift+Q）または Ctrl+Q は元のディレクトリを維持します。[Yazi](yazi.md) と同じ終了操作です。

ラッパーは [LAZYGIT_NEW_DIR_FILE](https://github.com/jesseduffield/lazygit/blob/v0.66.3/README.md#changing-directory-on-exit) と呼び出しごとの一時ファイルを使用します。通常の復帰時にファイルを削除し、正常終了かつ有効なディレクトリが通知された場合だけ移動します。ディレクトリ移動自体が失敗しない限り lazygit の終了コードを維持します。

WezTerm の Ctrl+Shift+G は別の操作で、新規タブで lazygit を起動するため元のシェルの cwd は変更しません。[WezTerm](wezterm.md) 参照。

## UI 設定

`.config/lazygit/config.yml` の主な設定：

| 設定 | 効果 |
| --- | --- |
| language: ja | 日本語 UI |
| nerdFontsVersion: 3 | Nerd Font v3 のグリフ |
| showNumstatInFilesView: true | ファイル一覧の追加・削除行数 |
| showDivergenceFromBaseBranch: arrowAndNumber | 基準ブランチとの差分方向・数 |
| showWholeGraph: true | ログにコミットグラフ全体を表示 |

ファイル編集・オープンには VS Code を利用します。リンクは BROWSER が設定されていればそれを、なければ xdg-open を使用します。クリップボードコピーは OSC 52 を端末に送信するため、端末側の対応が必要です。

## Git ページャ

| モード | コマンド |
| --- | --- |
| 通常 | `delta --dark --paging=never` |
| 左右並列 | `delta --dark --paging=never --side-by-side` |

どちらもダーク表示でページングは lazygit が担当します。ページャ切替操作はインストール済みバージョンのアプリ内キーガイドで確認してください。
delta は mise 管理です。失敗時は `mise which delta` と `.config/lazygit/config.yml` を確認してください。
