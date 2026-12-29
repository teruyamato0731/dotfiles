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

# Check act's managed XDG configuration with a synthetic workflow. Listing
# requires no Docker daemon; image selection is checked when Docker is available.
act_bin="$("${mise}" -C "${HOME}" which act)"
test -x "${act_bin}"
"${act_bin}" --version
test "$(realpath -e -- "$HOME/.config/act/actrc")" = "$(realpath -e -- "$repo/.config/act/actrc")"
(
  fixture="$(mktemp -d)"
  trap 'rm -rf -- "$fixture"' EXIT
  cd "$fixture"
  {
    printf 'name: act config check\non: push\njobs:\n'
    for version in latest 26.04 24.04 22.04; do
      printf '  check-%s:\n    runs-on: ubuntu-%s\n    steps:\n      - run: echo check\n' "${version//./-}" "$version"
    done
  } > workflow.yml
  export XDG_CONFIG_HOME="$HOME/.config" HOME="$fixture"
  "${act_bin}" push -W workflow.yml --list --secret GITHUB_TOKEN=act-config-check \
    > act.log 2>&1 || { cat act.log >&2; exit 1; }
  for version in latest 26.04 24.04 22.04; do
    grep -Fq "check-${version//./-}" act.log || { cat act.log >&2; exit 1; }
  done
  printf 'act configuration list checks passed (4 Ubuntu labels)\n'
  # act v0.2.98 may contact the Docker API even in dry-run mode.
  if ! command -v docker >/dev/null 2>&1 || ! docker info >/dev/null 2>&1; then
    printf 'Skipping act image selection dry-run: Docker daemon unavailable\n'
    exit 0
  fi
  "${act_bin}" push -W workflow.yml --dryrun --pull=false --no-cache-server --log-prefix-job-id \
    --secret GITHUB_TOKEN=act-config-check > act.log 2>&1 || { cat act.log >&2; exit 1; }
  for version in latest 26.04 24.04 22.04; do
    awk -v job="[check-${version//./-}]" -v image="Start image=ghcr.io/catthehacker/ubuntu:act-$version" \
      'index($0, job) && index($0, image) { found=1 } END { exit !found }' act.log || { cat act.log >&2; exit 1; }
  done
  printf 'act configuration dry-run checks passed (4 Ubuntu labels)\n'
)

# Clipboard dependencies follow the profile; no real Wayland session is needed.
command -v zsh >/dev/null
if [[ "$profile" == host ]]; then
  test -x "$(command -v wl-copy)"
  test "$(dpkg-query -W -f='${db:Status-Status}' wl-clipboard)" = installed
else
  if [[ "$(dpkg-query -W -f='${db:Status-Status}' wl-clipboard 2>/dev/null || true)" == installed ]]; then
    printf 'Unexpected wl-clipboard package in dev profile\n' >&2
    exit 1
  fi
fi
bash "${repo}/script/check_clipboard.sh" "$("${mise}" -C "${HOME}" which yazi)"

# Discover dotfiles-only tasks without executing them through mise.
"${mise}" -C "${repo}" tasks info setup >/dev/null
"${mise}" -C "${repo}" tasks info nvim:sync >/dev/null
for task in bootstrap bootstrap:dev bootstrap:host bootstrap:completions bootstrap:fonts bootstrap:tio bootstrap:wezterm nvim:sync setup; do
  if "${mise}" -C "${HOME}" tasks info "$task" >/dev/null 2>&1; then
    printf 'Unexpected global dotfiles task: %s\n' "$task" >&2
    exit 1
  fi
done
(
  fixture="$(mktemp -d)"
  trap 'rm -rf -- "$fixture"' EXIT
  printf '[tasks.build]\nrun = "true"\n' > "$fixture/mise.toml"
  "${mise}" trust "$fixture/mise.toml"
  test "$("${mise}" -C "$fixture" tasks ls --hidden --name-only)" = build
)
printf 'Dotfiles task scope checks passed\n'
bash "${repo}/script/check_setup.sh"
bash "${repo}/script/check_gsw.sh" "$("${mise}" -C "${HOME}" which fzf)"
bash "${repo}/script/check_git_wsw.sh" "$("${mise}" -C "${HOME}" which fzf)"
bash "${repo}/script/check_git_amend.sh" "$("${mise}" -C "${HOME}" which fzf)"
bash "${repo}/script/check_gg.sh" "$("${mise}" -C "${HOME}" which fzf)" "$("${mise}" -C "${HOME}" which bat)"
bash "${repo}/script/check_git_linetotal.sh"
bash "${repo}/script/check_rgf.sh" "$("${mise}" -C "${HOME}" which rg)" \
  "$("${mise}" -C "${HOME}" which fzf)" "$("${mise}" -C "${HOME}" which bat)"

# The managed directories must resolve to the repository configuration.
for config in bash/dotfiles.bashrc git/dotfiles.gitconfig git/delta.gitconfig; do
  test "$(realpath -e -- "$HOME/.config/$config")" = "$(realpath -e -- "$repo/.config/$config")"
done

# Check the actual Bash startup and ensure reinstalling did not duplicate
# the managed source command.
test "$(grep -Fc -- 'source ~/.config/bash/dotfiles.bashrc' "$HOME/.bashrc")" -eq 1
bash --noprofile --rcfile "$HOME/.bashrc" -ic \
  '[[ "$GIT_PS1_SHOWDIRTYSTATE" == true ]] && declare -F gcd gg y lg >/dev/null'

# Use an isolated Git config rather than changing the user's global config.
git_config="$(mktemp)"
trap 'rm -f -- "$git_config"' EXIT
git config --file "$git_config" --add include.path \~/.config/git/dotfiles.gitconfig
test "$(git config --file "$git_config" --get include.path)" = \~/.config/git/dotfiles.gitconfig
test "$(git config --file "$git_config" --includes --get init.defaultBranch)" = main
test "$(git config --file "$git_config" --includes --get core.editor)" = 'code --wait'
test "$(git config --file "$git_config" --includes --get core.pager)" = delta
test "$(git config --file "$git_config" --includes --get merge.conflictStyle)" = zdiff3
if git config --file "$git_config" --includes --get alias.linetotal; then
  printf 'Unexpected linetotal alias in shared Git config\n' >&2
  exit 1
fi

# Check the zsh completion configuration syntax.
zsh -n "${repo}/.config/zsh/zshrc.d/20-completion.zsh"
# Verify the Git subcommands are registered for Tab completion.
zsh -ic '
  typeset -a git_user_commands
  zstyle -a ":completion:*:*:git:*" user-commands git_user_commands &&
  [[ " ${(j: :)git_user_commands} " == *" amend:stage files interactively and amend the latest commit "* &&
     " ${(j: :)git_user_commands} " == *" wsw:select a remote branch and open it in a worktree "* &&
     " ${(j: :)git_user_commands} " == *" linetotal:count lines in tracked files "* ]]
'

# Verify the shared gg function and external editor binding after all zsh integrations load.
zsh -ic '(( ${+functions[gg]} ))'
zsh -ic '[[ "$(bindkey "^X^E")" == *" edit-command-line" ]]'

# Verify both WezTerm context hooks are registered in an interactive shell.
zsh -n "${repo}/.config/zsh/zshrc.d/85-wezterm.zsh"
TERM_PROGRAM=WezTerm zsh -ic '
  (( ${chpwd_functions[(Ie)_dotfiles_wezterm_tab_context]} )) &&
  (( ${precmd_functions[(Ie)_dotfiles_wezterm_tab_context]} ))
'

# Check the shared fzf candidate generator in both shells with the installed fd.
bash -n "${repo}/.config/shell/fzf.sh"
zsh -n "${repo}/.config/shell/fzf.sh"
(
  fixture="$(mktemp -d)"
  trap 'rm -rf -- "$fixture"' EXIT
  fd_bin="$("${mise}" -C "${HOME}" which fd)"
  export PATH="${fd_bin%/*}:${PATH}"
  cd "$fixture"
  mkdir -p src/dir .git
  touch 'src/日本 語.txt' src/.hidden .git/ignored
  for shell in bash zsh; do
    "$shell" -c '
      source "$1"
      candidates() {
        local cmd_word="$1"
        COMP_WORDS=("$1")
        _fzf_compgen_path "$2" | sort
      }
      for base in . src; do
        args=(--hidden --exclude .git .)
        [ "$base" = . ] || args+=("$base")
        files="$(fd --type f "${args[@]}" | sort)"
        paths="$(fd "${args[@]}" | sort)"
        [ "$files" != "$paths" ] || exit 1
        for cmd in cat bat; do
          [ "$(candidates "$cmd" "$base")" = "$files" ] || exit 1
        done
        for cmd in code nvim ""; do
          [ "$(candidates "$cmd" "$base")" = "$paths" ] || exit 1
        done
      done
    ' "$shell" "${repo}/.config/shell/fzf.sh"
  done
)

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
