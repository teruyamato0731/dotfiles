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

bash "${repo}/script/check_completions.sh"
bash "${repo}/script/check_nvim.sh"

if [[ "${profile}" == host ]]; then
  test -f "${HOME}/.local/share/fonts/MoralerspaceNeon-Regular.ttf"
  test -f "${HOME}/.local/share/fonts/MoralerspaceNeonHW-Regular.ttf"
  wezterm --version
  test -L "${HOME}/.config/ubuntu-xdg-terminals.list"
fi

printf 'Installation checks passed (%s)\n' "${profile}"
