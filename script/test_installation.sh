#!/usr/bin/env bash
set -euo pipefail

# Integration test for a disposable Ubuntu 26.04 environment only:
# the installer invokes sudo and modifies HOME.
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
profile="${1:-dev}"
if [[ "$#" -gt 1 || ( "${profile}" != dev && "${profile}" != host ) ]]; then
  printf 'Usage: %s [dev|host]\n' "$0" >&2
  exit 2
fi

target="${HOME}/dotfiles"
if [[ -e "${target}" || -L "${target}" ]]; then
  if [[ "$(realpath -e -- "${target}")" != "${repo}" ]]; then
    printf 'Refusing to replace existing %s\n' "${target}" >&2
    exit 1
  fi
else
  ln -s -- "${repo}" "${target}"
fi

bash "${repo}/install.sh" "${profile}"

# Exercise an upgrade from the previous seven-plugin set without modifying
# the real installed checkouts. Run the same sync task in isolated Nvim data.
(
  fixture="$(mktemp -d)"
  trap 'rm -rf -- "$fixture"' EXIT
  data="${XDG_DATA_HOME:-$HOME/.local/share}/nvim"
  opt="${fixture}/data/nvim/site/pack/core/opt"
  mkdir -p "$opt"
  for plugin in "$data/site/pack/core/opt/"*; do
    [[ "${plugin##*/}" == monokai-pro.nvim ]] || cp -a --reflink=auto -- "$plugin" "$opt/"
  done
  cp -a --reflink=auto -- "$data/dotfiles-treesitter" "${fixture}/data/nvim/"
  mise="$(command -v mise || true)"
  mise="${mise:-$HOME/.local/bin/mise}"
  nvim="$("$mise" -C "$HOME" which nvim)"
  env GIT_ALLOW_PROTOCOL= XDG_DATA_HOME="$fixture/data" XDG_CACHE_HOME="$fixture/cache" \
    XDG_STATE_HOME="$fixture/state" "$nvim" --headless -u "$HOME/.config/nvim/init.lua" -i NONE \
    -l "$repo/script/check_nvim.lua" missing-theme
  test ! -e "$opt/monokai-pro.nvim"
  "$mise" -C "$HOME" exec -- env XDG_DATA_HOME="$fixture/data" XDG_CACHE_HOME="$fixture/cache" \
    XDG_STATE_HOME="$fixture/state" bash "$repo/.config/mise/tasks/nvim/sync"
  for plugin in "$data/site/pack/core/opt/"*; do
    test "$(git -C "$plugin" rev-parse HEAD)" = "$(git -C "$opt/${plugin##*/}" rev-parse HEAD)"
  done
  "$mise" -C "$HOME" exec -- env GIT_ALLOW_PROTOCOL= XDG_DATA_HOME="$fixture/data" \
    XDG_CACHE_HOME="$fixture/cache" XDG_STATE_HOME="$fixture/state" \
    "$nvim" --headless -u "$HOME/.config/nvim/init.lua" -i NONE \
    -l "$repo/script/check_nvim.lua" theme
  printf 'Neovim theme upgrade checks passed\n'
)

# Simulate the previous managed Bash block before reinstalling. Keep its
# marker intact so this exercises mise's in-place block update on upgrade.
test "$(grep -Fc -- 'source ~/.config/bash/dotfiles.bashrc' "$HOME/.bashrc")" -eq 1
sed -i 's|~/.config/bash/dotfiles.bashrc|~/.bashrc.custom|g' "$HOME/.bashrc"

printf 'Re-run installer to verify idempotency (%s)\n' "${profile}"
bash "${repo}/install.sh" "${profile}"

if grep -Fq -- 'source ~/.bashrc.custom' "$HOME/.bashrc"; then
  printf 'Old Bash source command remains after reinstall\n' >&2
  exit 1
fi

bash "${repo}/script/check_installation.sh" "${profile}"
git -C "${repo}" diff --exit-code -- .config/nvim/nvim-pack-lock.json
