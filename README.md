<div align="center">

# dotfiles

***Ubuntu 26.04 LTS 向けの個人用 dotfiles***

[![Open in Dev Containers](https://img.shields.io/static/v1?label=Dev%20Containers&message=Open&color=blue&logo=visualstudiocode)](https://vscode.dev/redirect?url=vscode://ms-vscode-remote.remote-containers/cloneInVolume?url=https://github.com/teruyamato0731/dotfiles)
[![Ubuntu 26.04](https://img.shields.io/badge/Ubuntu%2026.04-orange?logo=ubuntu&logoColor=white)](https://releases.ubuntu.com/26.04/)
[![license](https://img.shields.io/github/license/teruyamato0731/dotfiles)](https://github.com/teruyamato0731/dotfiles/blob/main/LICENSE)
[![CI](https://github.com/teruyamato0731/dotfiles/actions/workflows/ci.yml/badge.svg)](https://github.com/teruyamato0731/dotfiles/actions/workflows/ci.yml)

</div>

## 概要

mise を中心に、Ubuntu 26.04 LTS の開発ツールと設定を管理します。
Bash・zsh、Git、fzf、Yazi、lazygit、Neovim の共通開発環境に加え、物理ホスト向けに WezTerm やフォント、Wayland クリップボードを導入できます。

## インストール

### 前提条件

- Bash、sudo、apt-get
- Git（リポジトリをクローンする場合）、または curl・wget のいずれか

~~~bash
sudo apt-get update
sudo apt-get install -y git
~~~

### プロファイル

| プロファイル | 用途 |
| --- | --- |
| `dev`（既定） | コンテナ・リモート環境を含む共通開発環境 |
| `host` | dev に加えてフォント・tio・WezTerm・wl-clipboard を導入する物理ホスト向け環境 |

### インストール手順

物理ホストでは次のコマンドを実行します。CLI 中心の環境では末尾を `dev` に変更してください。

~~~bash
git clone https://github.com/teruyamato0731/dotfiles.git ~/dotfiles
~/dotfiles/install.sh host
~~~

<details><summary>curl・wget を使う場合</summary>

~~~bash
curl -fsSL https://raw.githubusercontent.com/teruyamato0731/dotfiles/main/install.sh | bash -s -- host
wget -qO- https://raw.githubusercontent.com/teruyamato0731/dotfiles/main/install.sh | bash -s -- host
~~~

パイプ経由でもプロファイルは `bash -s --` の後に指定します。
dev を使用する場合は `host` を `dev` に置き換えます。

</details>

インストーラは APT パッケージ、mise、設定のシンボリックリンクを準備し、mise bootstrap でツールやプラグインを導入します。更新や再適用については [ツール管理](docs/tools.md) を参照してください。

### インストール後の個人設定

新しいシェルを開き、必要に応じて手動で実行します。

~~~bash
mise -C "$HOME/dotfiles" run setup
~~~

共有 Git 設定の include を未登録の場合だけ追加し、GitHub CLI の有効な認証がない場合にブラウザ認証（Git の通信方式は SSH）を開始します。
このタスクはインストーラ・bootstrap・Docker ビルド・Dev Container の自動構築からは実行されません。
Git の author identity は必要に応じて個別に設定してください。詳細は [Git](docs/git.md) を参照してください。

## Docker・Dev Container での利用

### Docker

ホストに直接インストールせず、公開イメージを試すことができます。

~~~bash
docker run --rm -it ghcr.io/teruyamato0731/dotfiles:latest bash
~~~

### Dev Container

VS Code に [Dev Containers](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers) 拡張機能を導入します。

~~~bash
code --install-extension ms-vscode-remote.remote-containers
git clone https://github.com/teruyamato0731/dotfiles.git ~/dotfiles
code ~/dotfiles
~~~

コマンドパレット（Ctrl+Shift+P）から Dev Containers: Reopen in Container を実行します。
既存のワークスペースを選択して開く場合は Open Workspace in Container... も利用できます。
コンテナ作成時に `./install.sh`（dev）が実行されます。

VS Code のワークスペース推奨拡張機能は Tombi、ShellCheck、Markdown All in One、Dev Containers、Docker です。
Dev Container 内で自動導入する拡張機能は前者3件です。詳細は [ツール管理](docs/tools.md#vs-code) を参照してください。

<details><summary>すべての Dev Container に dotfiles を適用する場合</summary>

VS Code のユーザー設定（Open Settings (JSON)）に以下を追加します。

~~~json
{
    "dotfiles.repository": "https://github.com/teruyamato0731/dotfiles.git",
    "dotfiles.installCommand": "./install.sh",
    "dotfiles.targetPath": "~/dotfiles"
}
~~~

</details>

WezTerm からの Docker 接続、タブ・ペイン操作は [WezTerm](docs/wezterm.md) を参照してください。

## クリップボード

Bash・zsh 共通の `clip` / `cliptee` は標準入力を Wayland または OSC 52 でコピーします。host の `clipfile PATH...` と Yazi の Ctrl+Y は Wayland クリップボードにファイルの URI を登録します。詳細・制約は [クリップボード操作](docs/shell.md#クリップボード操作) を参照してください。

## ドキュメント

- [ツール管理・CLI の使い方](docs/tools.md)
- [Bash・zsh・fzf](docs/shell.md)
- [Git](docs/git.md)
- [zsh の設定詳細](docs/zsh.md)
- [WezTerm・Docker](docs/wezterm.md)
- [Neovim](docs/nvim.md)
- [Yazi](docs/yazi.md)
- [lazygit](docs/lazygit.md)

[ドキュメント一覧](docs/README.md)・[開発規約](AGENTS.md) も参照してください。
