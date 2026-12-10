#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
profile="${1:-dev}"
if [[ "$#" -gt 1 || ( "${profile}" != dev && "${profile}" != host ) ]]; then
  printf 'Usage: %s [dev|host]\n' "$0" >&2
  exit 2
fi

mise="$(command -v mise || true)"
mise="${mise:-${HOME}/.local/bin/mise}"
test -x "${mise}"
"${mise}" --version

gh_bin="$("${mise}" -C "${HOME}" which gh)"
test -x "${gh_bin}"
"${gh_bin}" --version

# The managed directories must resolve to the repository configuration.
for config in bash/dotfiles.bashrc git/dotfiles.gitconfig git/delta.gitconfig; do
  test "$(realpath -e -- "$HOME/.config/$config")" = "$(realpath -e -- "$repo/.config/$config")"
done

# Check the actual Bash startup and ensure reinstalling did not duplicate
# the managed source command.
test "$(grep -Fc -- 'source ~/.config/bash/dotfiles.bashrc' "$HOME/.bashrc")" -eq 1
bash --noprofile --rcfile "$HOME/.bashrc" -ic \
  '[[ "$GIT_PS1_SHOWDIRTYSTATE" == true ]] && declare -F gcd y lg >/dev/null'

# Use an isolated Git config rather than changing the user's global config.
git_config="$(mktemp)"
trap 'rm -f -- "$git_config"' EXIT
git config --file "$git_config" --add include.path \~/.config/git/dotfiles.gitconfig
test "$(git config --file "$git_config" --get include.path)" = '~/.config/git/dotfiles.gitconfig'
test "$(git config --file "$git_config" --includes --get init.defaultBranch)" = main
test "$(git config --file "$git_config" --includes --get core.editor)" = 'code --wait'
test "$(git config --file "$git_config" --includes --get core.pager)" = delta
test "$(git config --file "$git_config" --includes --get merge.conflictStyle)" = zdiff3

# Check syntax and the final interactive keymap after all integrations load.
zsh -n "$repo/.config/zsh/zshrc.d/30-zle.zsh"
zsh -n "$repo/.config/zsh/zshrc.d/60-keybindings.zsh"
TERM_PROGRAM=WezTerm zsh -ic '
  [[ "$(bindkey "^X^E")" == *" edit-command-line" ]] &&
  [[ "$(bindkey "\e[13;2u")" == *" insert-newline" ]] &&
  [[ "$(bindkey "\e[27;2;13~")" == *" insert-newline" ]] &&
  [[ "$(bindkey "^M")" == *" accept-line" ]] &&
  [[ "$(bindkey "^R")" == *" fzf-history-widget" ]] &&
  [[ "$(bindkey "^I")" == *" fzf-tab-complete" ]] &&
  zle -l .dotfiles-edit-command-line .dotfiles-fzf-history-widget
'

bash "$repo/script/check_completions.sh"
bash "${repo}/script/check_nvim.sh"

if [[ "${profile}" == host ]]; then
  test -f "${HOME}/.local/share/fonts/MoralerspaceNeon-Regular.ttf"
  test -f "${HOME}/.local/share/fonts/MoralerspaceNeonHW-Regular.ttf"
  wezterm --version
  test -L "${HOME}/.config/ubuntu-xdg-terminals.list"
fi

printf 'Installation checks passed (%s)\n' "${profile}"
