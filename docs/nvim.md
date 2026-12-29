# Neovim

dev・host の両プロファイルで mise により Neovim を導入します。設定は `.config/nvim/` にあり、ディストリビューションではなくネイティブ Lua API と組み込みの実験的なパッケージ管理機能 vim.pack を使用します。基本編集、fuzzy 検索、ファイル管理、Git 差分、ステータス行、Tree-sitter、C/C++・Python・TOML の LSP と補完を提供します。追加言語やプラグインは実際の利用上の必要性に応じて導入します。

## 導入・更新

新規・既存環境とも通常のインストーラを使用します。

~~~bash
~/dotfiles/install.sh host
# コンテナの場合
~/dotfiles/install.sh dev
~~~

`~/.config/nvim` をリポジトリへリンクし、bootstrap で nvim:sync を実行します。Neovim は mise で 0.12.6 に固定し、8つのプラグインは nvim-pack-lock.json でコミットまで固定します。既存の fzf・fd・rg・bat を利用するため、別のプラグインマネージャや Nerd Font は不要です。

### 既存環境の更新

dotfiles の変更を取得後、ツール・プラグイン・パーサを同期する前に他の Neovim を終了します。

~~~bash
mise -C "$HOME" install
mise -C "$HOME/dotfiles" run nvim:sync
bash ~/dotfiles/script/check_nvim.sh
~~~

APT パッケージの追加がある場合は先に `mise -C "$HOME" bootstrap packages apply --manager apt --yes` を実行します。Lua 設定や文書のみの変更ではツール導入・同期は不要です。

ネイティブのパッケージディレクトリ `~/.local/share/nvim/site/pack/core/opt`（または XDG 対応パス）に無関係なプラグインがある場合は、同期前に別の場所へ退避します。同期は管理外の項目を拒否します。既定のアプリ名と `~/.config/nvim` が対象であり、別のアプリ名・設定ディレクトリは自動同期しません。

プロジェクト固有の mise 環境を有効にしたシェルで起動します。

~~~bash
nvim .
nvim README.md
~~~

EDITOR・VISUAL の既定は edit のままです。Git・lazygit・Yazi のエディタ設定は維持し、VS Code と併用できます。[ツール管理](tools.md) 参照。

## 対応言語とプラグイン

| 言語 | ハイライト | LSP | 手動フォーマッタ |
| --- | --- | --- | --- |
| C/C++ | Tree-sitter | clangd-22 | clangd |
| Python | Tree-sitter | ty、Ruff | Ruff |
| TOML | Tree-sitter | Tombi（mise 設定では mise も追加） | Tombi |
| Lua、Markdown | 同梱 Tree-sitter | — | — |
| HTML | Tree-sitter（Markdown 内の HTML を含む） | — | — |
| Bash、YAML、JSON、KDL | Tree-sitter | — | — |
| その他 | 標準ランタイム | — | — |

| プラグイン | 役割 |
| --- | --- |
| which-key.nvim | キーバインドの案内 |
| fzf-lua | ファイル・テキスト・バッファ・Git 状態の選択 |
| oil.nvim | ディレクトリ編集 |
| gitsigns.nvim | Git 差分・hunk 操作 |
| lualine.nvim | ステータス行 |
| monokai-pro.nvim | Monokai Extended に近い配色 |
| nvim-lspconfig | ネイティブ LSP 向けの設定データ |
| nvim-treesitter | 固定パーサ・query の導入 |

バージョンの管理元はプラグイン定義、ロックファイル、mise 設定です。補完、クリップボードプロバイダの検出、端末、インデント、折り畳みは標準機能を使用します。Lua・Markdown・Bash・YAML・JSON 向け LSP、追加の補完エンジンや端末統合プラグインは導入しません。

## 基本操作

Neovim 内の `:Tutor` で対話チュートリアルを実行できます。学習中は矢印キーやマウスも使用できます。Normal モードの操作前に Esc を押します。

| キー | 操作 |
| --- | --- |
| i | カーソル前で Insert モードに入る |
| Esc | Normal モードへ戻る |
| v / V | 文字単位／行単位の Visual 選択 |
| h j k l | 左・下・上・右へ移動 |
| 5j / 3k | 相対行番号で移動 |
| w / b | 次／前の単語へ移動 |
| yy / dd | 行を yank／削除 |
| p | Vim レジスタから貼り付け |
| u / Ctrl+R | undo／redo |
| /text、n、N | 検索・一致箇所の移動 |
| :nohlsearch | 検索強調を解除 |
| :w | 保存 |
| :q / :wq | 終了／保存して終了 |
| :q! | 未保存の変更を破棄して終了 |
| :help | 組み込みヘルプ |

Normal は操作、Insert は入力、Visual は選択、: は Ex コマンドです。例えば i、テキスト入力、Esc、:w、Enter の順で編集・保存します。

## 追加キーバインド

leader は Space です。Space を押して待つと WhichKey が候補を表示します。標準の operator・motion も案内します。

| キー（Normal モード） | 操作 |
| --- | --- |
| Space, w | 保存 |
| Space, y + motion / Space, y, y | システムクリップボードへ yank |
| Space, Y | 現在行をシステムクリップボードへ yank |
| Space, t, t | プロジェクトルートで端末分割 |
| Ctrl+S | 保存（端末がキーを通す場合） |
| Space, ? | キーマップ一覧（WhichKey がなくても利用可） |
| Space, f, f | プロジェクト内ファイル検索 |
| Space, f, g | ripgrep によるテキスト検索 |
| Space, f, b | バッファ検索 |
| Space, f, r | 最近開いたファイル |
| Space, f, h | ヘルプタグ検索 |
| Space, f, . | 最後の picker を再開 |
| Space, e | 現在ファイルのディレクトリで Oil を開く |
| Space, g, g | Git 状態 picker |
| Space, g, p | hunk プレビュー |
| Space, g, b | 現在行の blame |
| Space, g, d | index との差分 |
| Space, g, s | hunk の stage／unstage |
| ]c / [c | 次／前の変更（追跡ファイル） |
| gd / gD | 定義／宣言へ移動（対応 LSP） |
| K | hover |
| grr / gri / grn | 参照／実装／名前変更（標準 LSP） |
| Space, c, a | code action |
| Space, c, r | シンボル名変更 |
| Space, c, f | 手動フォーマット |
| Space, c, d | 行の診断を表示 |
| Space, c, q | 診断を quickfix に出力 |
| ]d / [d | 次／前の診断 |

端末のフロー制御が Ctrl+S を捕捉する場合は :w または Space, w を使います。Ctrl+P と Insert モードの Ctrl+S は標準動作を維持します。WhichKey は Nerd Font を必要としないテキストラベルを使用します。

## ファイル・バッファ・ウィンドウ

バッファは開いたファイル、ウィンドウはバッファの表示領域、タブページはウィンドウのグループです。

| VS Code の操作 | Neovim の操作 |
| --- | --- |
| ファイルを開く | `:edit path`（Tab 補完） |
| ディレクトリを閲覧 | :Oil、Space, e、nvim .（基本モードでは :Explore / netrw） |
| エディタ切替 | :ls、:buffer N、:bnext、:bprev、Ctrl+^ |
| エディタを閉じる | :bdelete |
| 分割 | :split、:vsplit |
| 分割間移動 | Ctrl+W の後に h/j/k/l |
| 分割を閉じる | Ctrl+W の後に c |
| ファイル内検索 | /pattern |
| 問題一覧 | :copen、:lopen（Quickfix / Location List） |
| 端末 | :terminal または Space, t, t（`Ctrl+\\` の後 Ctrl+N で Normal に戻る） |

### 端末と外部 CLI

Space, t, t は現在ファイルの最寄りの Git ルート（なければ現在のウィンドウの cwd）で下側に端末を開きます。端末ウィンドウの作業ディレクトリだけを変更します。
`Ctrl+\\` の後 Ctrl+N で Normal に戻り、Ctrl+W の後 h/j/k/l でウィンドウを切り替え、exit でシェルを終了します。Terminal モードの Esc は再割り当てしません。

長時間利用するシェル、Codex、Yazi、lazygit には Dev Container 内も含め [WezTerm](wezterm.md) のペイン・タブを利用します。Neovim 内では Oil と Git picker を利用できます。追加の端末・ファイルマネージャ・lazygit プラグインは導入せず、既存のシェル連携と EDITOR/VISUAL を維持します。

### プロジェクト検索

Space, f, f はファイル名、Space, f, g はテキスト検索です。現在ファイルの最寄りの Git ルート（worktree を含む）、Git 管理外ならウィンドウの cwd を使います。無名・特殊バッファでは cwd から探索します。
隠しファイルも含みますが ignore 規則は適用されます。テキスト検索は .git・.jj を明示的に除外します。Enter で選択、Esc で終了、picker 内の Ctrl+V / Ctrl+S で縦／横分割します。Normal の Ctrl+S 保存と Ctrl+P は維持します。
fzf-lua が picker を管理し、シェルの FZF_* やキー設定は変更しません。

### Oil のファイル管理

Oil はディレクトリを編集可能なバッファとして表示します。

| キー | 操作 |
| --- | --- |
| Enter | ファイル／ディレクトリを開く |
| - | 親ディレクトリ |
| g. | 隠しファイル表示切替 |
| gP | ファイルプレビュー |
| gS | 縦分割で開く |
| g? | Oil のヘルプ |
| :w / Space, w / Ctrl+S | 変更内容の確認・適用 |

ファイル名編集で改名、新しい行でファイル作成（末尾 / でディレクトリ）、行削除で削除を指定します。保存時に確認してから実際の操作を行います。削除はゴミ箱ではなく完全削除です。書き込み前に確認し、u で取り消すか :q! で編集を破棄します。Oil の標準 Ctrl+P・Ctrl+S はエディタのキーを維持するため無効化し、ファイルアイコンプラグインは導入しません。

### Git とステータス行

Gitsigns は追跡ファイルの差分を sign column に表示します。]c / [c で移動、Space, g, p でプレビュー、Space, g, s で stage／unstage します。hunk 用キーはバッファローカルで、diff ウィンドウでは標準の差分移動を維持します。
`:Gitsigns reset_hunk` は意図的に変更を破棄する場合だけ使います（専用キーなし）。Git 状態 picker は確認用で、直接 stage/unstage/reset するキーを無効化しています。リポジトリ全体の操作は lazygit、Git CLI、VS Code を利用してください。

Lualine はモード・ブランチ・差分数・診断数・相対パス・エンコーディング・ファイル形式/種別・カーソル位置を共通ステータス行に表示します。Monokai Pro の専用テーマを再利用し、Normal の a（背景 #57584f、文字 #f8f8f2）と b（文字 #c0c1b5）のみ調整します。Nerd Font は不要です。自動 blame は無効で、言語サーバは対象バッファで起動します。
gcd の後に nvim . を起動したり、別ペインで rgf・Yazi・lazygit を使ったりできます。

## C/C++・Python 開発

| ツール | バージョン | 用途 |
| --- | --- | --- |
| clangd | 22.x（APT） | C/C++ LSP・clang-format ベースの整形 |
| ty | 1.0.0 | Python 型解析・移動・hover・補完 |
| Ruff | 0.17.6 | Python lint・code action・import 整理・整形 |

clangd は mise の [bootstrap.packages] から Ubuntu 26.04 の clangd-22 を導入し、明示的に clangd-22 を起動します。パッチ更新は Ubuntu に従います。追加 APT ソース、バージョンなしのリンク、update-alternatives は不要です。
ty・Ruff は aqua 管理の独立 Rust バイナリであり、サーバのための Python 環境や Node.js は不要です。
nvim-lspconfig v2.13.0 は設定データのみを提供し、vim.lsp.config・vim.lsp.enable を利用します。Mason や外部補完エンジンは使いません。実行可能なサーバだけを有効化し、対象バッファで起動します。

### C/C++

実際のプロジェクトのビルド設定で compilation database を生成します。CMake の例：

~~~bash
cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
~~~

clangd は祖先ディレクトリや一般的なビルドディレクトリから compile_commands.json を探索します。必要に応じてプロジェクトの .clangd（CompilationDatabase: build）やシンボリックリンクでデータベースを指定します。既存のデータベースは不用意に上書きしません。
プロジェクトのコンパイルフラグ・コンパイラ・include ディレクトリを尊重し、グローバルな C++ 標準や query-driver 許可リストは設定しません。クロスコンパイラなどを利用する場合もプロジェクト側で必要な設定を行います。
`:LspClangdSwitchSourceHeader` でソース・ヘッダーを切り替えます。整形は clangd とプロジェクト固有の .clang-format を使用します。共通 C/C++ スタイルは配布・強制せず、各プロジェクトで管理します。

### Python

プロジェクトのインタプリタ・依存関係を利用します。uv の例：

~~~bash
uv sync --locked
uv run --locked nvim .
~~~

ty は有効な Python 環境またはプロジェクトルートの .venv を検出します。非標準のインタプリタは ty.toml の environment.python または pyproject.toml の [tool.ty.environment] で指定します。型検査ルールは ty.toml または [tool.ty] に置き、Pyright 固有設定の自動変換は行いません。
Ruff もプロジェクト設定に従います。プロジェクトの ty・Ruff が PATH 上で優先される場合があるため、意図した mise/uv 環境から起動します。グローバルツールは補助であり、プロジェクト CI やロック済み依存関係の検査に代わるものではありません。
hover・補完は ty、フォーマット・import 整理は Ruff が担当します。両方が診断を出すため重複する場合があります。グローバルなルール上書きは行いません。

## TOML 開発

Tombi 1.11.3 を aqua で両プロファイルに導入します。補完、診断、schema、整形を提供し、個別設定は tombi.toml などのプロジェクト設定で管理します。リモート schema を取得する場合があるため、オフライン環境ではローカル schema や [schema] の enabled = false を必要に応じて使用します。統合テストは schema 検証を無効化した fixture を使います。

既存の mise 実行ファイルの LSP（mise lsp）も補助的に利用します。mise 設定ファイル名、mise/・.mise/ 配下のプロファイル設定や conf.d のみに接続します。Tombi と競合しないよう mise 側の補完・hover・整形を無効化し、タスク移動・mise 固有の診断・code action を残します。診断が重複する場合があります。mise が PATH になくても Tombi は利用できます。[mise LSP](https://mise.jdx.dev/ide-integration.html#language-server) 参照。

独立した TOML ツールとしても使用できます。

~~~bash
tombi lint path/to/file.toml
tombi format --check path/to/file.toml
~~~

グローバルの整形・lint ポリシーは強制しません。Tombi・mise LSP のために言語固有のシステムパッケージや Node.js を追加する必要はありません。

## LSP 補完・編集

Insert モードではサーバ指定のトリガー文字（メンバアクセスのドットなど）で補完します。Ctrl+Space または標準 Ctrl+X Ctrl+O で明示的に候補を取得し、Ctrl+N / Ctrl+P で移動、Ctrl+Y で確定、Ctrl+E で閉じます。Insert・Select モードの Ctrl+S は標準 signature help を維持します。Tab・Enter の通常動作を変更せず、自動選択もしません。

標準 LSP の grr（参照）、gri（実装）、grn（名前変更）、gra（code action）を利用できます。Ctrl+O は以前のジャンプ位置へ戻ります。WhichKey の Code グループにも操作があります。
診断は sign・下線・virtual text を使用します。]d / [d で移動し、Space, c, d で現在行の詳細を表示します。ステータス行には診断数を表示します。

Space, c, f で明示的に整形します。指定されたフォーマッタ（C/C++ は clangd、Python は Ruff、TOML は Tombi）のみを使用し、保存するまでディスク上のファイルは変更されません。保存時の自動整形・import 整理・code action は行いません。プロジェクト固有の lint・整形コマンドも引き続き利用できます。

`:checkhealth vim.lsp` でクライアントを確認し、設定変更後は `:lsp restart` で再起動します。接続できない場合は `:set filetype?` と `:echo executable("clangd-22")`（対象サーバの実行ファイルに置換）を確認します。

## Tree-sitter ハイライト

固定した nvim-treesitter（main API）と aqua の tree-sitter CLI 0.27.2 を利用します。追加パーサは C、C++、Python、Bash、TOML、YAML、JSON、KDL、HTML です。HTML と依存クエリ html_tags を同期し、標準の Markdown injection により HTML ブロック・インラインタグ・属性・属性値も着色します。Lua・Markdown は Neovim 同梱パーサを利用し、JSONC・zsh は通常の構文ハイライトを維持します。追加 LSP、Node.js、APT パッケージは不要です。

bootstrap または明示的な nvim:sync でパーサを同期します。バイナリ・query は通常のユーザー向けパーサとは別の `stdpath("data")/dotfiles-treesitter` に配置し、固定プラグインの定義をリビジョンの管理元とします。同期は欠損・古いパーサや query を修復します。通常起動時にダウンロード・ビルドは行いません。不完全なら管理パスを有効化せず、標準ハイライトを利用します。
調査は `:checkhealth vim.treesitter`、`:InspectTree`、`:Inspect` を使います。プラグインが読み込まれていれば `:checkhealth nvim-treesitter` も使用できます。利用できない場合は起動時メッセージと同期状態を確認します。
管理対象を変更するために :TSInstall / :TSUpdate を使わず、同期タスクを利用してください。再現性の対象はリビジョンであり、コンパイラ出力のバイト単位の一致ではありません。

[mise Neovim Cookbook](https://mise.jdx.dev/mise-cookbook/neovim.html) を参考に mise 設定の run 文字列を Bash、複数行の Python/Bash shebang 付き文字列を各言語としてハイライトします。他の TOML は対象外です。Bash タスクの MISE・USAGE メタデータのコメントは各行を TOML・KDL としてハイライトします。
独自インデント・折り畳み・text object・自動整形は追加しません。

## テーマ

[monokai-pro.nvim](https://github.com/loctvl842/monokai-pro.nvim) の Classic フィルターを採用し、bat・Yazi の Monokai Extended に近づけます。リビジョンは `a68e38b8e55d69a215d0f02598900a79c356da9d` に固定し、通常背景 #232629（WezTerm と同色）、補助背景（dark1） #202326、通常文字 #f8f8f2、紫 #be84ff、コメント #75715e を上書きします。Markdown のコードブロックとその区切りの背景は dark1 を利用し、通常背景よりわずかに暗くします。端末パレット・アイコンはテーマから変更しません。Lualine は専用テーマ、fzf-lua は Neovim の色を利用します。

既存環境では変更取得後、他の Neovim を終了して `mise -C "$HOME/dotfiles" run nvim:sync` を実行してください。未同期の場合は従来どおり基本設定・標準テーマにフォールバックします。

構文解析・Tree-sitter capture・LSP セマンティックトークンにより着色対象が異なるため、bat とすべてのトークンの色が一致することは保証しません。Markdown に限り太字 #f92672（bold）、斜体 #e42e70（italic）、見出し #fd971f（既存スタイルを維持）を上書きします。その他はテーマの定義を利用し、太字と斜体の重なりは標準の Tree-sitter capture の合成に委ねます。

## エディタ設定とクリップボード

filetype と EditorConfig のインデント設定を維持します。行番号・マウス・永続 undo・検索強調・分割方向は `.config/nvim/lua/config/options.lua` で設定します。
無名レジスタを OS クリップボードに切り替えません。y・p は内部編集用、Space, y + motion（例 iw）、Space, y, y / Space, Y は行のコピー、Visual 選択後 Space, y は選択のコピーに使います。プロバイダがあれば標準の `"+y` も利用できます。

Neovim がプロバイダを自動選択します。端末が対応し、優先度の高い他のプロバイダがなければ OSC 52 も使用します。独自プロバイダや環境固有の検出はありません。デスクトップからの貼り付けは端末の Ctrl+Shift+V（通常 Insert モード）を使用し、端末からのクリップボード読み取りは未対応の場合があります。
問題時は `:checkhealth vim.provider` と [Neovim のクリップボード仕様](https://neovim.io/doc/user/provider.html#clipboard) を確認します。実際のデスクトップ転送は端末・環境に依存します。

## プラグイン管理

通常起動では導入・更新しません。欠損やロックとの不一致がある場合は警告して基本設定で起動します。変更取得後に他の Neovim を終了し、明示的に同期します。

~~~bash
mise -C "$HOME/dotfiles" run nvim:sync
~~~

不足する固定プラグインを導入し、異なるリビジョンを復元して Tree-sitter を同期します。ロックファイルは更新しません。管理外・追跡済み変更のある checkout は拒否します。ネイティブ vim.pack と Git を利用します。

プラグイン追加・更新時のメンテナ手順：

1. `.config/nvim/lua/config/packages.lua` の正確なタグ・コミットを変更する。新規の場合は src、name、version を追加する。
2. Neovim を再起動する。ロック更新まで基本モードの警告が出る場合がある。
3. `:lua vim.pack.add(require("config.packages").specs, { confirm = false })` で変更した定義を明示的に登録する。
4. `:lua vim.pack.update()` を実行し、候補リビジョンを確認して :w で適用する（:q でキャンセル）。
5. 再起動・動作確認・ロック差分確認を行い、定義とロックを一緒にコミットする。変更を取り消す場合は両ファイルを復元して再同期する。

削除時は定義と関連設定を除き、再起動後に `:lua vim.pack.del({"plugin-name"})` を明示的に実行します。ロック差分を確認してコミットします。既知のリビジョンへ復元する場合は定義・ロックを Git から戻して同期します。`:help vim.pack` を参照してください。

## 検証とトラブルシューティング

~~~bash
nvim --version
mise -C "$HOME/dotfiles" run nvim:sync
bash ~/dotfiles/script/check_nvim.sh
~~~

両プロファイルの自動テストでは固定・基本モード起動、Classic の実ハイライト・Lualine・再起動時の配色、旧プラグイン構成からの同期、プラグイン同期とロックの不変性、キー・オプション、Git ルート、Gitsigns・Oil、パーサ・Markdown HTML injection・強調表示の capture と色・mise injection、実際の C/C++・Python・TOML LSP 接続・診断・手動整形・保存時整形がないことを検証します。プロジェクト端末の子シェル cwd と元ウィンドウへの復帰も検証します。Git/curl のガードは同期済み状態で該当コマンドによるダウンロードがないことを確認するもので、完全なネットワーク隔離ではありません。

ホスト・Dev Container での対話確認：

- Space, f, f / Space, f, g で検索、Space, e で閲覧。
- ソースを開いて補完・定義移動・診断・手動整形を確認し、:checkhealth vim.lsp で調べる。
- mise 設定を開いて :InspectTree で埋め込み構文を確認。
- 機密でない文字列を Space, y でコピーしてホストのアプリに貼り付け、Ctrl+Shift+V で Neovim へ貼り付け。
- 必要なら Space, t, t で pwd・exit を試す。別端末で十分なら WezTerm のペインを使う。

CI は実際のデスクトップクリップボード転送・キー伝達・対話 picker・ファイル操作を保証しません。手動編集の検証には使い捨てファイルを利用します。

| 症状 | 最初に確認すること |
| --- | --- |
| 起動時の警告・エラー | :messages、:checkhealth、nvim --clean |
| プラグイン・パーサ不足 | Neovim を終了して mise -C "$HOME/dotfiles" run nvim:sync |
| LSP 未接続 | :set filetype?、:checkhealth vim.lsp、プロジェクト環境 |
| ハイライト | :checkhealth vim.treesitter、:InspectTree |
| クリップボード | :checkhealth vim.provider、端末の貼り付け |
| キーが届かない | :verbose map、端末・プラグイン固有のキー |

同期失敗時は報告されたパスと Git・ネットワークアクセスを確認します。他の設定・プラグイン checkout をバックアップなしで削除しないでください。

### 性能測定（任意）

同じマシン・シェル・作業ディレクトリで clean 起動と比較します。ログは一時ディレクトリを使用して上書きを避けます。

~~~bash
logs="$(mktemp -d)"
nvim --clean --headless --startuptime "$logs/clean.log" +qall
nvim --headless --startuptime "$logs/configured.log" +qall
tail -n 5 "$logs/clean.log" "$logs/configured.log"
~~~

GNU time が既にある場合はピーク RSS と経過時間も比較できます。

~~~bash
/usr/bin/time -f 'elapsed=%e s, peak RSS=%M KiB' nvim --clean --headless +qall
/usr/bin/time -f 'elapsed=%e s, peak RSS=%M KiB' nvim --headless +qall
~~~

複数回測定し、単発のコールドスタートではなく代表値を比較します。空のエディタの headless 起動であり、対話操作の遅延・LSP 子プロセス込みのメモリではありません。実プロジェクトの負荷は別に測ります。単一 runner の結果を CI の性能閾値としたり、比較だけのためにツールを追加したりしません。

Dev Container 内でも同じ設定を使用し、GUI は不要です。
