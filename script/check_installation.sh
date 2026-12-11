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

# Verify the external editor binding after all zsh integrations load.
zsh -ic '[[ "$(bindkey "^X^E")" == *" edit-command-line" ]]'

# Verify both WezTerm context hooks are registered in an interactive shell.
zsh -n "${repo}/.config/zsh/zshrc.d/85-wezterm.zsh"
TERM_PROGRAM=WezTerm zsh -ic '
  (( ${chpwd_functions[(Ie)_dotfiles_wezterm_tab_context]} )) &&
  (( ${precmd_functions[(Ie)_dotfiles_wezterm_tab_context]} ))
'

bash "${repo}/script/check_completions.sh"
bash "${repo}/script/check_nvim.sh"

if [[ "${profile}" == host ]]; then
  test -f "${HOME}/.local/share/fonts/MoralerspaceNeon-Regular.ttf"
  test -f "${HOME}/.local/share/fonts/MoralerspaceNeonHW-Regular.ttf"
  wezterm --version
  wezterm --config-file "${repo}/.config/wezterm/wezterm.lua" show-keys >/dev/null
  test -L "${HOME}/.config/ubuntu-xdg-terminals.list"
fi

printf 'Installation checks passed (%s)\n' "${profile}"
