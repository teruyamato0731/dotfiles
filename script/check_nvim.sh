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

# Exercise the native project terminal without loading plugins or touching
# the system clipboard. The main startup checks cover options and mappings.
check "${nvim}" --headless -u NONE -i NONE \
  -l "${repo}/script/check_nvim_terminal.lua" "${config}" "${tmp}/terminal fixture"

# A synchronized install must not fetch Git objects or parser archives.
# Intercept curl only for sync/parser checks, not LSP schema fetching.
mkdir -p "${tmp}/no-download"
cat > "${tmp}/no-download/curl" <<'EOF'
#!/usr/bin/env bash
printf 'unexpected curl call\n' >> "${DOTFILES_TEST_CURL_MARKER}"
exit 1
EOF
chmod +x "${tmp}/no-download/curl"
no_download=(env GIT_ALLOW_PROTOCOL= PATH="${tmp}/no-download:${PATH}" DOTFILES_TEST_CURL_MARKER="${tmp}/curl-called")
check "${no_download[@]}" "${mise}" -C "${HOME}/dotfiles" run nvim:sync
check "${no_download[@]}" "${mise}" -C "${HOME}" exec -- "${nvim}" --headless -u "${config}/init.lua" -i NONE \
  -l "${repo}/script/check_nvim_treesitter.lua"
# Test fallback with the real locked plugin but an empty parser data dir.
check "${no_download[@]}" XDG_DATA_HOME="${tmp}/parser-fallback-data" \
  "${nvim}" --headless -u NONE -i NONE -l "${repo}/script/check_nvim_treesitter.lua" \
  missing "${config}" "${XDG_DATA_HOME:-${HOME}/.local/share}/nvim/site/pack/core/opt/nvim-treesitter"
test ! -e "${tmp}/curl-called"
check env GIT_ALLOW_PROTOCOL= "${mise}" -C "${HOME}" exec -- "${nvim}" --headless -u "${config}/init.lua" -i NONE \
  -l "${repo}/script/check_nvim.lua" locked "${tmp}/git-fixture"

# Use an isolated cache and start twice. The fixed theme may regenerate
# its cache when selecting Classic; compare actual highlight colors both times.
for _ in 1 2; do
  check "${no_download[@]}" "${mise}" -C "${HOME}" exec -- env XDG_CACHE_HOME="${tmp}/theme-cache" \
    "${nvim}" --headless -u "${config}/init.lua" -i NONE \
    -l "${repo}/script/check_nvim.lua" theme
  test -s "${tmp}/theme-cache/nvim/monokai-pro-classic.json"
done
test ! -e "${tmp}/curl-called"

# Real language servers: use a separate Nvim process and disposable project.
# The shell retains the fixture until all checks have exited.
check env GIT_ALLOW_PROTOCOL= "${mise}" -C "${HOME}" exec -- "${nvim}" --headless -u "${config}/init.lua" -i NONE \
  -l "${repo}/script/check_nvim_lsp.lua" "${tmp}/lsp-fixture"

# TOML servers have their own fixture and process, independent of
# the C/C++ and Python integration test. Keep the LSP log isolated so a
# server crash can be diagnosed without printing the user's existing log.
if ! check env GIT_ALLOW_PROTOCOL= XDG_STATE_HOME="${tmp}/toml-lsp-state" \
  "${mise}" -C "${HOME}" exec -- "${nvim}" --headless -u "${config}/init.lua" -i NONE \
  -l "${repo}/script/check_nvim_lsp_toml.lua" "${tmp}/toml-lsp-fixture"; then
  log="${tmp}/toml-lsp-state/nvim/lsp.log"
  if [[ -f "${log}" ]]; then
    printf '\nTOML LSP server log (last 100 lines):\n' >&2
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
