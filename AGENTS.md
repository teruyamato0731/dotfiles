# AGENTS.md

## リポジトリの目的

Ubuntu 26.04 LTS 向けの個人用 dotfiles と開発ツールを管理する。
変更はパッケージ導入、HOME 配下のファイル、シェル起動、Git 設定、グローバル CLI に影響し得る。インストーラの変更は一般のアプリケーションコードではなくシステム設定の変更として扱う。

## 対応プロファイル

- dev（既定）：CLI 中心の開発環境。
- host：dev に物理ホスト用フォント、tio、WezTerm を追加。

共通開発ツールは dev に含める。コンテナ・リモートでは不要または不適切な依存だけ host に追加する。bootstrap:host の bootstrap:dev への依存を維持する。共有設定は dev、host 設定は host タスクと固有の宣言的設定を選択する。

## 主なファイル

| パス | 役割 |
| --- | --- |
| install.sh | APT 前提パッケージ、mise、リンクを準備しプロファイルを選択して bootstrap |
| .config/mise/config.toml | 共通ツール・バージョン・環境変数・alias・dotfiles の管理元 |
| .config/mise/config.host.toml | host 固有の宣言的設定 |
| mise.toml、mise.host.toml | dotfiles 専用タスクの依存関係とプロファイル選択 |
| .mise/tasks/ | File task（bootstrap の追加処理、Neovim 同期、手動 setup） |
| .config/bash/dotfiles.bashrc | Bash の対話設定・関数 |
| .config/git/dotfiles.gitconfig | Git 共有設定 |
| .config/zsh/ | zsh の分割設定 |
| .devcontainer/ | Ubuntu 26.04 の開発・プレビュー環境 |
| .github/workflows/ci.yml | Docker・Dev Container・host・再インストール検証 |
| README.md、docs/ | 利用者向け導入・操作・設定・制約 |

## 設定の方針

既存の mise の仕組みを優先し、install.sh に無関係な導入ロジックを追加しない。

- [tools]：mise 管理のツール。
- [env]：環境変数。
- [shell_alias]：単純なエイリアス。
- [dotfiles]：ファイル、リンク、管理ブロック。
- mise タスク：コマンドや条件分岐が必要な bootstrap 処理。
- install.sh：初期前提パッケージと bootstrap の調整に限定。

手動の個人設定は `mise -C "$HOME/dotfiles" run setup` に集約し、bootstrap の依存・インストーラ・Docker/Dev Container の自動処理に組み込まない。認証・SSH 鍵に関する操作は利用者の対話操作に委ねる。Git author identity は利用者が設定する。
include.path のチルダは展開せず保存する。既存設定の読み取り失敗を未設定扱いしない。

同じ設定を複数層で管理するのは必要な場合のみとし理由を記載する（VS Code の推奨拡張と Dev Container の自動導入は用途が異なる）。ツールバージョンは既存方式で固定し、固定値を無断で latest などの浮動値に変更しない。C/C++ のフォーマット・ビルド・言語固有の設定は各プロジェクトで管理する。

## シェルの方針

実行可能なシェルスクリプト・mise タスクは zsh 固有の場合を除き Bash を使う。

- Bash スクリプトは #!/usr/bin/env bash を使用。
- .config/zsh/ では zsh 固有構文を許容。
- .config/shell/ は Bash・zsh の両方で読み込めるよう維持する（例外は明記）。
- 複雑な実行スクリプトは理由がなければ set -euo pipefail を使用。
- 意図的な分割や glob を除きパラメータ展開は引用する。
- Bash の文字列・ファイル判定は [[ ... ]]、算術判定は (( ... )) を優先。
- 関数内の変数は local を使用。
- エラー・警告は標準エラーへ出力。
- 周辺コードの書式を維持し、再実行可能な処理にする。

文書と CI を更新せずに新たなシェル依存を追加しない。

## 安全性

利用者が明示的に依頼しない限り、検証だけを目的として利用者のホストで install.sh を直接実行しない。
インストーラは sudo、APT の導入・更新、ネットワークからのツール導入、HOME のファイル・リンク変更、シェル・Git の動作変更を行い得る。

静的検証を先に実施し、全インストール検証は使い捨ての Ubuntu 26.04 コンテナ、Dev Container、CI で行う。
明示的な互換性・バックアップ方針なしに既存設定を削除・上書き・移行しない。
秘密情報、認証トークン、SSH 秘密鍵、マシン固有識別子・私的パスをコミットしない。CI で実際の GitHub ログインや SSH 鍵登録を行わない。

## 検証

変更ファイルに応じて必要な確認を行う。Bash 変更時は少なくとも以下を実行し、各変更 Bash ファイルにも bash -n を実施する。

~~~bash
bash -n install.sh
~~~

ShellCheck が利用可能なら変更したシェルファイルを検査する。

~~~bash
shellcheck install.sh
~~~

mise 設定変更時は関連プロファイルと参照タスク・ファイルの存在を確認する。インストーラ、パッケージ、mise タスク、プロファイル、Dev Container の変更は使い捨て環境でビルドする。

~~~bash
docker build \
  --target preview \
  --build-arg DOTFILES_PROFILE=dev \
  -f .devcontainer/Dockerfile \
  .
~~~

host 固有の変更には以下も実施する。

~~~bash
docker build \
  --target preview \
  --build-arg DOTFILES_PROFILE=host \
  -f .devcontainer/Dockerfile \
  .
~~~

インストーラの冪等性を維持し、適切な使い捨て環境で同一プロファイルを2回実行して両方成功することを確認する。個人設定のテストは一時 Git 設定と模擬 gh を利用する。
Docker・ネットワーク・sudo・必要ツールが利用できない場合、未実施項目を明記し、完全に検証済みと主張しない。
Markdown のみの変更ではリンク、アンカー、表、コードブロック、差分を確認する。CI の paths-ignore を回避する目的で実装やワークフローを変更しない。

## ドキュメント・言語方針

- README、docs、AGENTS.md は日本語。
- Issue・PR body は原則日本語。
- PRタイトル・ブランチ名・コミットメッセージは英語。
- コマンド出力・エラーメッセージ・識別子は英語を基本とする。
- 既存コードコメントを日本語化するためだけの変更は行わない。

インストール・前提条件・プロファイル・主要機能の概要が変わる場合は README を更新する。詳細な使い方、キー、alias、ツール動作・設定は該当 docs に記載し、実装詳細だけのために README を肥大化させない。

## 変更範囲

- 依頼された作業に限定し、無関係なファイルの整形・リファクタリングを行わない。
- 明示的な破壊的変更が必要な場合を除き後方互換性を維持する。
- 固定バージョン変更時はネットワークが利用可能なら関連リリースノートを確認する。
- 生成キャッシュ、ローカル履歴、マシン固有ファイルを変更しない。
- 完了前に git diff を確認し、挙動の変更・検証結果・未確認事項を明確にまとめる。
