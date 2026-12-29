# Git の設定と操作

## 共有設定と個人設定

共有 Git 設定は `.config/git/dotfiles.gitconfig` にあり、mise が設定ディレクトリを `~/.config/git` にリンクします。
インストール後、新しいシェルで個人設定タスクを手動実行します。

~~~bash
mise -C "$HOME/dotfiles" run setup
~~~

タスクはグローバルの `include.path` にリテラルの `~/.config/git/dotfiles.gitconfig` を未登録の場合だけ追加します。他の include は維持し、読み取りエラー時は中断します。チルダを展開せず保存することで HOME が異なる環境でも同じ設定を利用できます。

~~~bash
git config --global --get-all include.path
~~~

Git の author identity は必要に応じて自身で設定します。setup は変更しません。プロジェクトごとに異なる場合はローカル設定を利用してください。

~~~bash
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
~~~

旧配置（`~/.gitconfig.custom`）から移行する場合は、新しい include を登録後、旧 include が dotfiles 管理の設定を参照していたことを確認してから除去してください。既存の独自設定は残し、読み取りエラーがある場合は修復してから作業します。旧リンクは自動削除されません。詳細は [PR #60 の移行手順](https://github.com/teruyamato0731/dotfiles/pull/60) を参照してください。

## 既定設定

- エディタは `code --wait`、新規リポジトリの既定ブランチは main。
- push 時、新規ブランチの追跡先を自動設定。
- ページャは delta（ダーク表示、行番号、ハイパーリンク、n/N による差分移動）。
- コンフリクト表示は zdiff3。

## GitHub 認証

github.com と gist.github.com の credential helper に GitHub CLI を使用します。PATH から gh を解決するため、mise によるバージョン更新に追従します。

setup は `gh auth status --hostname github.com --active` を確認し、成功すればログインを省略します。失敗時のみ以下を実行します。

~~~bash
gh auth login --hostname github.com --git-protocol ssh --web
~~~

ブラウザ認証や SSH 鍵に関するプロンプトに従ってください。既存認証を削除する必要はありません。
credential helper は共有設定に含まれるため `gh auth setup-git` は不要です。
setup と bootstrap の違いは [ツール管理](tools.md#個人設定) を参照してください。

## エイリアス

| コマンド | 操作 |
| --- | --- |
| `git aliases` | エイリアスをソートして一覧表示 |
| `git b` | ページャなしでブランチ一覧を表示 |
| `git bd` | ブランチ削除（branch -d） |
| `git cp` | cherry-pick |
| `git graph` | ブランチ・タグ・リモート・コミットグラフを表示 |
| `git pp` | prune 付き pull |
| `git rpull` | rebase 付き pull |
| `git ss` / `git sp` | 未追跡ファイルを含む stash / pop |
| `git fixup [COMMIT]` | fzf でコミットを選択して fixup コミットを作成 |
| `git rb [COMMIT]` | fzf で rebase 対象を選択し autosquash 付き対話 rebase |
| `git fpush` | force-with-lease 付き push |
| `git undo` | 親コミットへ mixed reset |
| `git update` | submodule を再帰的に初期化・更新（4並列） |

## git linetotal

従来どおり `git linetotal` で実行します。共有 Git エイリアスではなく、PATH 上の `bin/git-linetotal` を使用します。zsh の Git コマンド補完にも登録しています。

リポジトリルートを基準に、現在の作業ツリーに存在する追跡済みの通常ファイルの改行数（GNU `wc -l` と同じ定義）を集計します。未追跡ファイル・削除済みファイル・シンボリックリンク・サブモジュールのディレクトリは対象外です。同一パスは一度だけ集計し、特殊文字を含むファイル名にも対応します。

出力は合計の数値1行のみです（対象なしは `0`）。サブディレクトリから実行してもリポジトリ全体を集計します。Git または wc が失敗した場合は非ゼロで終了します。

## git amend

`git amend`（`bin/git-amend`）は直前のコミットを `git commit --amend --no-edit` で更新します。追加引数は commit にそのまま渡します。すでにステージング済みの変更があれば fzf を開かず直接 amend します。

ステージング済みの変更がない場合は、変更ファイルが1件でも fzf を開きます。作業ツリーがクリーンなら何も実行せず終了します。

| キー | 操作 |
| --- | --- |
| Tab / Shift+Tab | 選択ファイルをステージング / 解除 |
| Ctrl+Space | 選択ファイルのステージング状態を切替 |
| Ctrl+A / Ctrl+U | リポジトリ全体をステージング / 解除 |
| Ctrl+R | 候補の再取得 |
| Ctrl+O | VS Code で開く |
| Enter | ステージング済みの変更で amend |
| Esc | amend を中止 |

一覧はリポジトリルート基準の変更状態・ファイル名を表示します。改名は削除と追加に分け、未追跡ファイルは個別に表示します。特殊文字は表示用にエスケープしますが、操作には元のパスを使います。プレビューは削除・ステージング済み・未ステージング・未追跡に応じた差分または内容を表示します。

ステージング済みの変更がなければ Enter でも amend しません。Esc や fzf の異常終了時にも amend せず、それまでのステージング操作は維持します。作業ファイルの変更破棄や自動巻き戻しは行いません。HEAD が必要です。

## ブランチ切替

`gsw [QUERY]` はローカルブランチと origin のリモート追跡ブランチをブランチ名順に表示します。シンボリック参照は除外し、同名の場合はローカルを優先します。origin 以外のリモート追跡ブランチは対象外です。自動 fetch は行いません。

Enter（または単一候補の自動選択）で既存のローカルブランチに切り替え、origin にのみ存在する場合は明示的に origin を追跡するローカルブランチを作成します。Ctrl+Q は入力中の名前で新規ブランチを作成します。Esc やエラー時には切替を行わず、失敗の終了コードを維持します。プレビューには候補に対応する完全な参照名を使用します。

## worktree

`git wsw`（`bin/git-wsw`）は次の手順で作業用ディレクトリを開きます。

1. `git fetch origin` を実行する。失敗した場合は古い候補を使わず終了する。
2. origin のリモート追跡ブランチからシンボリック参照と、名前に archive・wip を含むブランチを除外する。HEAD を含む通常のブランチや、コミットメッセージにこれらの語を含むブランチは除外しない。ブランチ名・短縮コミット ID・コミットメッセージを fzf に表示し、完全な参照名でプレビューする。
3. 隣接ディレクトリ `<repository>.worktrees/<branch-name>` に worktree を作成する（ブランチ名の `/` は `-` に置換、`#` は除去）。ローカルブランチがあればそれを使い、なければ origin の選択ブランチを明示的に追跡するブランチを作成する。
4. VS Code で開く（直下に .code-workspace があればそのファイルを優先）。

Esc や候補取得・選択の失敗時には worktree を作成しません。ただし先行する fetch によるリモート追跡参照や FETCH_HEAD の更新は維持されます。

通常のリポジトリのルート・サブディレクトリ・既存 worktree から実行できます。空白・引用符を含むパスにも対応します。bare repository や separate Git directory などの特殊な構成は対象外です。

生成先が既に存在する場合は、そのパスが Git 作業ツリーのルートであり、呼び出し元と Git 共通ディレクトリが一致し、HEAD が選択したローカルブランチ（`refs/heads/<branch>`）を参照するときだけ再利用します。
命名規則により `feature/foo` と `feature-foo`、`fix/#123` と `fix/123` などは同じパスになります。別ブランチの worktree、別リポジトリ、通常ディレクトリ、ファイル、シンボリックリンク、detached HEAD などはエラー終了し、誤って VS Code で開きません。既存パスの削除・改名・ブランチ切替・強制作成は行いません。

origin、fd、fzf、code CLI が必要です。外部コマンドのため、呼び出し元シェルの cwd は変化しません。

## lazygit・delta

`lg` は lazygit の正常終了時に最終リポジトリへ移動するシェル関数です。操作とページャ設定は [lazygit](lazygit.md) を参照してください。通常の `git diff` では delta を直接使用します。
