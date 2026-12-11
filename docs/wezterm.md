# WezTerm・Docker 連携

WezTerm は物理 Ubuntu ホスト向けの host プロファイルで導入します。

~~~bash
~/dotfiles/install.sh host
~~~

dev は共有 CLI 環境のみを導入し、WezTerm・フォントを含みません。設定は `.config/wezterm` から `~/.config/wezterm` にリンクします。

## Ubuntu の既定端末

host は `~/.config/ubuntu-xdg-terminals.list` をリンクし、xdg-terminal-exec（Ubuntu の端末ショートカットを含む）の優先端末を WezTerm に設定します。dev は管理しません。
既存の非管理ファイルがある場合は内容を確認し、バックアップへ移動してから host を適用してください。

~~~bash
xdg-terminal-exec --print-id
~~~

期待する desktop entry は `org.wezfurlong.wezterm.desktop` です。

## ウィンドウ設定

- 初期サイズは150列×40行、起動時に最大化。
- Moralerspace Neon HW、サイズ12、行間1.1。
- Humanoid dark (base16)、fancy tab bar。
- スクロールバック100,000行、スクロールバー有効、ベル無効。
- Kitty keyboard protocol を有効化。

## キーバインド

| キー | 操作 |
| --- | --- |
| Ctrl+Shift+D | 実行中の Docker コンテナを fuzzy 選択 |
| Ctrl+Shift+T | 新規タブ（Docker ペインからは同一コンテナ） |
| Ctrl+Shift+G | 現在のコンテナまたはホストで lazygit を新規タブ起動 |
| Ctrl+Shift+W | 現在のペインを確認なしで閉じる |
| Alt+Enter | 左右分割 |
| Alt+Shift+Enter | 上下分割 |
| Alt+H/J/K/L | 左・下・上・右のペインへ移動 |
| Ctrl+Shift+矢印 | ペインサイズ変更 |
| Alt+1 ～ Alt+9 | タブ選択 |
| Ctrl+Backspace | 前の単語を削除 |
| Ctrl+Delete | 次の単語を削除 |

## プロジェクト中心のタブタイトル

アクティブペインに基づき、1始まりのタブ番号（Alt+1～9 と対応）とプロジェクト名を表示します。

- `1: ~`
- `2: dotfiles`
- `3: bite-cpp · nvim`
- `4: bachelor-thesis · codex`
- `5: mppi-navigation · Docker`

手動タイトルを設定した場合は自動名・補助情報より優先し、番号は維持します。
それ以外は zsh の通知した Git worktree ルート名（Git 管理外なら現在のディレクトリ名）を使用します。ホームは ~、ルートは / です。
zsh は標準出力が端末の場合にディレクトリ変更時（ZLE 内も含む）とプロンプト表示時に通知するため、アプリ実行中も名前を保持できます。通知がないホストペインは cwd のディレクトリ名、次にペインタイトルへフォールバックします。

ホストでは foreground_process_name が nvim・codex・edit・yazi・lazygit と識別できた場合のみ補助情報を付加します。通常のシェル名は付加せず、コマンド引数の解析は行いません。ラッパーを経由するなど、識別できない場合もあります。
Docker ペインでは Docker を付加し、初期名は Dev Container のワークスペース名、Compose の project/service、その他のコンテナ名です。zsh の通知があれば上書きし、設定のないコンテナでは初期名を保持します。Docker ペインではホスト cwd にフォールバックせず、内部プロセスも追跡しません。

手動タイトルの設定・解除：

~~~bash
wezterm cli set-tab-title 'manual title'
wezterm cli set-tab-title ''
~~~

設定変更後は WezTerm の再読み込みと新しい zsh（または exec zsh）が必要です。既存 Docker ペインは再接続してください。OSC 7・ディレクトリ継承は変更しません。

## Docker のタブとペイン

Ctrl+Shift+D は起動中のコンテナだけを表示します。Dev Container はワークスペース名とメタデータから作業ディレクトリ・ユーザーを解決します。Compose は project/service、その他はコンテナ名・イメージを表示します。作業ディレクトリは接続時に使用し、選択ラベルには含めません。

1. 選択すると検出した作業ディレクトリにログインシェルを起動。
2. OSC 1337 のユーザー変数 `wezterm_docker_container` にコンテナ ID を保持し、初期表示名も通知。
3. そのペインから新規タブ・分割を作ると同一コンテナへ接続。
4. Ctrl+Shift+G ではコンテナ内で exec lazygit を実行。

Docker 接続は専用 domain ではなく local domain の docker exec -it です。
新規タブ・分割ではコンテナ ID を再 inspect し、検出済みのワークスペースまたは設定上の作業ディレクトリから開始します。現在のシェルの cwd を必ずしも引き継ぐわけではありません。コンテナ停止時はエラーを通知し、ホストへ暗黙に切り替えません。タイトル更新だけの inspect やポーリングは行いません。

TERM=xterm-256color、COLORTERM=truecolor、TERM_PROGRAM=WezTerm を渡し、色とキー入力を維持します。コンテナ ID・初期名の通知にはコンテナ内の base64 が必要です。Docker 非接続ペインでは通常のローカル操作になります。

Dev Container 内では読み取れるプロセス環境から有効な VS Code Server の IPC ソケットとブラウザヘルパーを探し、VSCODE_IPC_HOOK_CLI・BROWSER と remote CLI の PATH を復元します。lazygit にも同じ環境を渡します。VS Code Server の内部実装に依存する best-effort の連携であり、取得できなければ通常どおり利用可能な最初のログインシェル（zsh、bash、sh）を起動します。

ホストのユーザーが Docker コマンドを実行できる必要があります。停止中のコンテナは起動してから選択してください。

## Neovim との併用

Neovim の Space, y（motion または Visual 選択）・Space, Y は利用可能なネイティブプロバイダでシステムクリップボードへコピーします。プロバイダ選択はコンテナ内も Neovim に委ねます。デスクトップからの貼り付けは Ctrl+Shift+V です。
Space, t, t は Neovim 内でプロジェクトルートのシェルを開きます。長時間のシェル・Yazi・lazygit などには WezTerm のタブ・ペインを利用します。[Neovim](nvim.md) 参照。

## ファイルのハイパーリンク

認識したソースパスをクリックすると、ホストの code CLI（--reuse-window --goto）で VS Code を開きます。

例：`src/main.py`、`src/main.py:42:5`、`./main.cpp:10`、`/absolute/path/main.cpp`。
ファイル名だけの場合は行番号が必要です。パス末尾まで照合し、github.com のようなドット付き親ディレクトリを部分リンクにしません。Web リンクは通常どおりです。

相対パスはクリック時のペインの cwd を利用し、ホスト上で解決します。コンテナ・SSH のパス変換や空白入りパスは非対応です。ホストに code CLI が必要です。

## 設定モジュール

| ファイル | 役割 |
| --- | --- |
| wezterm.lua | エントリポイント、起動、端末動作 |
| appearance.lua | フォント、色、外観、カーソル |
| tab_title.lua | アクティブペインの名前・補助情報・番号 |
| keybindings.lua | キーとアクション |
| hyperlinks.lua | ファイルリンクと VS Code 起動 |
| docker.lua | コンテナ検出、メタデータ、選択・ペイン操作 |
| docker_shell.lua | docker exec 引数とコンテナ内シェルの初期化 |
