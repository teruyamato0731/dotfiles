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
printf 'Re-run installer to verify idempotency (%s)\n' "${profile}"
bash "${repo}/install.sh" "${profile}"

bash "${repo}/script/check_installation.sh" "${profile}"
git -C "${repo}" diff --exit-code -- .config/nvim/nvim-pack-lock.json
