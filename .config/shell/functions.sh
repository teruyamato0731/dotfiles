# shellcheck shell=bash
# Functions that must run in the current shell or are shared by Bash and zsh.

# cd to a ghq repository, or open it in VS Code with Ctrl-O.
gcd() {
  local dir
  # Expand variables in the fzf preview shell, not in the calling shell.
  # shellcheck disable=SC2016
  local preview='
    cd -- "$(ghq root)/"{} || exit
    readme=$(fd -d 1 -t f -i -1 "^README(\..*)?$")
    [ -n "$readme" ] &&
      bat --color=always --style=plain --paging=never \
        --terminal-width="$FZF_PREVIEW_COLUMNS" \
        --wrap=character -- "$readme" ||
      eza --tree --level=2 --icons --color=always .
  '
  # shellcheck disable=SC2016
  dir="$(ghq list | fzf +m \
    --query "${1:-}" \
    --select-1 \
    --preview "$preview" \
    --header 'Press Enter to cd, Ctrl-O to open in code' --color header:italic \
    --bind 'focus:transform-preview-label(printf " %s " {})' \
    --bind 'ctrl-o:become(d="$(ghq root)"/{}; w=$(fd -d 1 -e code-workspace . "$d" | head -n 1); code "${w:-$d}")' \
    --bind 'ctrl-/:change-preview-window(down,70%,border-horizontal|hidden|)' \
    --prompt 'ghq> ')"
  if [ -n "${dir}" ]; then
    builtin cd -- "$(ghq root)/${dir}" && pwd
  fi
}

# Get a GitHub repository and enter its local ghq directory.
gg() {
  local dir
  # ghq get emits the full path of the repository on stdout; fzf and
  # clone progress still use the terminal/stderr. command bypasses this wrapper.
  dir="$(command gg "$@")" || return $?
  [ -n "$dir" ] || return 0

  if [ ! -d "$dir" ]; then
    printf 'gg: invalid repository directory: %s\n' "$dir" >&2
    return 1
  fi

  builtin cd -- "$dir" && pwd
}

# Launch yazi and follow its final working directory.
y() {
  if ! command -v yazi >/dev/null 2>&1; then
    echo "yazi is not installed." >&2
    return 127
  fi

  local tmp
  local cwd
  local result

  tmp="$(mktemp "${TMPDIR:-/tmp}/yazi-cwd.XXXXXX")" || return
  command yazi "$@" --cwd-file="$tmp"
  result=$?
  cwd="$(cat -- "$tmp" 2>/dev/null || true)"
  command rm -f -- "$tmp"

  if [ -n "${cwd}" ] && [ "${cwd}" != "${PWD}" ] && [ -d "${cwd}" ]; then
    builtin cd -- "${cwd}" || {
      echo "failed to cd to yazi cwd: ${cwd}" >&2
      return 1
    }
  fi

  return "${result}"
}

# Launch lazygit and follow its final repository directory.
lg() {
  if ! command -v lazygit >/dev/null 2>&1; then
    echo "lazygit is not installed." >&2
    return 127
  fi

  local tmp
  local cwd
  local result=0

  tmp="$(mktemp "${TMPDIR:-/tmp}/lazygit-cwd.XXXXXX")" || return

  LAZYGIT_NEW_DIR_FILE="$tmp" command lazygit "$@" || result=$?

  cwd="$(cat -- "$tmp" 2>/dev/null || true)"
  command rm -f -- "$tmp"

  if [ "$result" -eq 0 ] &&
    [ -n "$cwd" ] &&
    [ "$cwd" != "$PWD" ] &&
    [ -d "$cwd" ]; then
    builtin cd -- "$cwd" || return 1
  fi

  return "$result"
}

if [ -n "${WSL_DISTRO_NAME:-}" ]; then
  # For WSL, set Windows browser as default.
  export BROWSER='/mnt/c/Windows/System32/rundll32.exe url.dll,FileProtocolHandler'

  # This allows `gh browse` or `open .` to open the Windows browser.
  open() {
    local path="${1:-.}"
    explorer.exe "$(wslpath -w "${path}")"
  }
fi
