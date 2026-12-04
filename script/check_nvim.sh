#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
config="${HOME}/.config/nvim"
mise="$(command -v mise || true)"
mise="${mise:-${HOME}/.local/bin/mise}"
nvim="$("${mise}" -C "${HOME}" which nvim)"
test -x "${nvim}"
"${nvim}" --version | sed -n '1p'
test -L "${config}"
test "$(realpath -e "${config}")" = "$(realpath -e "${repo}/.config/nvim")"
"${mise}" -C "${HOME}" exec -- bash -c '[[ "$EDITOR" == edit && "$VISUAL" == edit ]]'

# Keep the Git fixture alive for the entire Neovim process, including
# scheduled Gitsigns callbacks. The EXIT trap owns all fixture cleanup.
tmp="$(mktemp -d)"
trap 'rm -rf -- "${tmp}"' EXIT
cp -- "${config}/nvim-pack-lock.json" "${tmp}/lock.json"

check() {
  if ! "$@" > "${tmp}/nvim.log" 2>&1; then
    cat "${tmp}/nvim.log" >&2
    return 1
  fi
  cat "${tmp}/nvim.log"
  if grep -Eq 'Error detected|Error executing lua|E[0-9]{3}:' "${tmp}/nvim.log"; then
    return 1
  fi
}

# Disable Git transports. A synchronized install and normal startup must
# work without fetching. This is not a network namespace isolation test.
check env GIT_ALLOW_PROTOCOL= "${mise}" -C "${HOME}" run nvim:sync
check env GIT_ALLOW_PROTOCOL= "${mise}" -C "${HOME}" exec -- "${nvim}" --headless -u "${config}/init.lua" -i NONE \
  -l "${repo}/script/check_nvim.lua" locked "${tmp}/git-fixture"

# Real language servers: use a separate Nvim process and disposable project.
# The shell retains the fixture until all checks have exited.
check env GIT_ALLOW_PROTOCOL= "${mise}" -C "${HOME}" exec -- "${nvim}" --headless -u "${config}/init.lua" -i NONE \
  -l "${repo}/script/check_nvim_lsp.lua" "${tmp}/lsp-fixture"

# Additional servers have their own fixture and process, independent of
# the C/C++ and Python integration test. Keep the LSP log isolated so a
# server crash can be diagnosed without printing the user's existing log.
if ! check env GIT_ALLOW_PROTOCOL= XDG_STATE_HOME="${tmp}/extra-lsp-state" \
  "${mise}" -C "${HOME}" exec -- "${nvim}" --headless -u "${config}/init.lua" -i NONE \
  -l "${repo}/script/check_nvim_lsp_extra.lua" "${tmp}/extra-lsp-fixture"; then
  log="${tmp}/extra-lsp-state/nvim/lsp.log"
  if [[ -f "${log}" ]]; then
    printf '\nAdditional LSP server log (last 100 lines):\n' >&2
    tail -n 100 -- "${log}" >&2
  fi
  exit 1
fi

# Starting before synchronization must work without installing plugins or
# writing the shared lockfile. Isolate all generated Neovim data.
check env GIT_ALLOW_PROTOCOL= XDG_DATA_HOME="${tmp}/data" \
  XDG_CACHE_HOME="${tmp}/cache" XDG_STATE_HOME="${tmp}/state" \
  "${nvim}" --headless -u "${config}/init.lua" -i NONE \
  -l "${repo}/script/check_nvim.lua" missing

cmp "${tmp}/lock.json" "${config}/nvim-pack-lock.json"
