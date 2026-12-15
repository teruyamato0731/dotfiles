#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d /tmp/dotfiles-clipboard.XXXXXXXX)"
trap 'rm -rf -- "$fixture"' EXIT
export CLIP_DATA="$fixture/data" CLIP_ARGS="$fixture/args" CLIP_INPUT="$fixture/input"
export CLIP_STDOUT="$fixture/stdout" CLIP_FAIL=0
mkdir -p "$fixture/bin" "$fixture/no-wl" "$fixture/minimal" "$fixture/work"
export PATH="$fixture/bin:$repo/bin:$PATH"
unset WAYLAND_SOCKET
export WAYLAND_DISPLAY=clipboard-test XDG_SESSION_TYPE=wayland
cat > "$fixture/bin/wl-copy" <<'WL'
#!/usr/bin/env bash
set -euo pipefail
if (( CLIP_FAIL != 0 )); then
  printf 'Mock Wayland connection failed\n' >&2
  exit "$CLIP_FAIL"
fi
printf '%s\0' "$@" > "$CLIP_ARGS"
cat > "$CLIP_DATA.tmp.$$"
mv -- "$CLIP_DATA.tmp.$$" "$CLIP_DATA"
WL
chmod +x "$fixture/bin/wl-copy"
for tool in bash base64 tee realpath; do
  ln -s -- "$(command -v "$tool")" "$fixture/no-wl/$tool"
done
# Prove clipfile needs only Bash, coreutils and wl-copy, not Python or jq.
for tool in bash realpath cat mv; do
  ln -s -- "$(command -v "$tool")" "$fixture/minimal/$tool"
done
ln -s -- "$fixture/bin/wl-copy" "$fixture/minimal/wl-copy"
export CLIP_NO_WL="$fixture/no-wl:$repo/bin"
expect_status() {
  local expected="$1" status=0
  shift
  "$@" || status=$?
  [[ "$status" == "$expected" ]]
}
printf '日本語\nfirst\tsecond\n\n' > "$CLIP_INPUT"
clip < "$CLIP_INPUT" > "$CLIP_STDOUT"
cmp "$CLIP_DATA" "$CLIP_INPUT"
[[ ! -s "$CLIP_STDOUT" ]]
cmp "$CLIP_ARGS" <(printf '%s\0' --type 'text/plain;charset=utf-8')
cliptee < "$CLIP_INPUT" > "$CLIP_STDOUT"
cmp "$CLIP_DATA" "$CLIP_INPUT"
cmp "$CLIP_STDOUT" "$CLIP_INPUT"
CLIP_FAIL=7 expect_status 7 clip < "$CLIP_INPUT"
CLIP_FAIL=7 expect_status 7 cliptee < "$CLIP_INPUT" > "$CLIP_STDOUT"
cmp "$CLIP_STDOUT" "$CLIP_INPUT"
WAYLAND_DISPLAY='' XDG_SESSION_TYPE='' WAYLAND_SOCKET=3 clip < "$CLIP_INPUT"
cmp "$CLIP_DATA" "$CLIP_INPUT"
expect_status 2 clip --trim-newline < "$CLIP_INPUT"
expect_status 2 cliptee --help < "$CLIP_INPUT"
# tee's own write errors must not be hidden by a successful copy.
if cliptee < "$CLIP_INPUT" > /dev/full; then exit 1; fi
cmp "$CLIP_DATA" "$CLIP_INPUT"
for shell in bash zsh; do
  if ! command -v "$shell" >/dev/null 2>&1; then
    printf 'Skipping %s: not installed locally\n' "$shell"
    continue
  fi
  "$shell" -c '
    before=$(set -o)
    clip < "$CLIP_INPUT" && cliptee < "$CLIP_INPUT" > "$CLIP_STDOUT" || exit
    after=$(set -o)
    [[ "$before" == "$after" ]]
  '
  cmp "$CLIP_DATA" "$CLIP_INPUT"
  cmp "$CLIP_STDOUT" "$CLIP_INPUT"
  expect_status 9 "$shell" -c 'set -o pipefail; (printf test; exit 9) | cliptee >/dev/null'
done
# OSC 52 writes to /dev/tty, even when stdout is redirected.
# A separate PATH guarantees that no real wl-copy is invoked.
for command in clip cliptee; do
  export CLIP_COMMAND="$command"
  TERM=xterm-256color script -qefc 'PATH="$CLIP_NO_WL" "$CLIP_COMMAND" < "$CLIP_INPUT" > "$CLIP_STDOUT"' /dev/null </dev/null > "$fixture/osc"
  LC_ALL=C grep -aoE $'\033]52;c;[A-Za-z0-9+/=]*\a' "$fixture/osc" > "$fixture/sequences"
  mapfile -t sequences < "$fixture/sequences"
  [[ "${#sequences[@]}" == 1 ]]
  encoded="${sequences[0]#$'\033]52;c;'}"
  encoded="${encoded%$'\a'}"
  printf '%s' "$encoded" | base64 --decode > "$fixture/decoded"
  cmp "$fixture/decoded" "$CLIP_INPUT"
  if [[ "$command" == clip ]]; then
    [[ ! -s "$CLIP_STDOUT" ]]
  else
    cmp "$CLIP_STDOUT" "$CLIP_INPUT"
  fi
done
# Also fall back when wl-copy is installed but no Wayland environment is indicated.
cp -- "$CLIP_DATA" "$fixture/before-osc"
TERM=xterm-256color script -qefc 'unset WAYLAND_DISPLAY WAYLAND_SOCKET XDG_SESSION_TYPE; clip < "$CLIP_INPUT" > "$CLIP_STDOUT"' /dev/null </dev/null > "$fixture/osc"
[[ ! -s "$CLIP_STDOUT" ]]
expected_osc="$(printf '\033]52;c;%s\a' "$(base64 --wrap=0 < "$CLIP_INPUT")")"
grep -aFq -- "$expected_osc" "$fixture/osc"
cmp "$CLIP_DATA" "$fixture/before-osc"
# No controlling terminal must fail, rather than emitting escape codes to stdout.
if setsid --wait env PATH="$CLIP_NO_WL" clip < "$CLIP_INPUT" > "$CLIP_STDOUT" 2> "$fixture/error"; then exit 1; fi
[[ ! -s "$CLIP_STDOUT" ]]
grep -Fq 'controlling terminal' "$fixture/error"

cd "$fixture/work"
mkdir 'dir space'
touch -- 'README.md' 'main.pdf' 'abstract.pdf' '-leading' $'日本語 #?%\047\042\t\n' $'raw-\x80\xff\xc3(\n\n' 'azAZ09-._~:!+@'
ln -s README.md symlink
PATH="$fixture/minimal:$repo/bin" clipfile README.md
printf 'file://%s/README.md\r\n' "$PWD" > "$fixture/expected"
cmp "$CLIP_DATA" "$fixture/expected"
cmp "$CLIP_ARGS" <(printf '%s\0' --type text/uri-list)
LC_ALL=C.UTF-8 PATH="$fixture/minimal:$repo/bin" clipfile main.pdf abstract.pdf 'dir space' . '-leading' $'日本語 #?%\047\042\t\n' symlink $'raw-\x80\xff\xc3(\n\n' 'azAZ09-._~:!+@'
printf 'file://%s/main.pdf\r\nfile://%s/abstract.pdf\r\nfile://%s/dir%%20space\r\nfile://%s\r\nfile://%s/-leading\r\nfile://%s/%%E6%%97%%A5%%E6%%9C%%AC%%E8%%AA%%9E%%20%%23%%3F%%25%%27%%22%%09%%0A\r\nfile://%s/README.md\r\nfile://%s/raw-%%80%%FF%%C3%%28%%0A%%0A\r\nfile://%s/azAZ09-._~%%3A%%21%%2B%%40\r\n' \
  "$PWD" "$PWD" "$PWD" "$PWD" "$PWD" "$PWD" "$PWD" "$PWD" "$PWD" > "$fixture/expected"
cmp "$CLIP_DATA" "$fixture/expected"
expect_status 2 clipfile
expect_status 1 clipfile README.md nonexistent
expect_status 1 clipfile ''
mkfifo fifo
expect_status 1 clipfile fifo
expect_status 127 env PATH="$CLIP_NO_WL" clipfile README.md
CLIP_FAIL=7 expect_status 7 clipfile README.md
cmp "$CLIP_DATA" "$fixture/expected"
# Absolute path text uses clip's backend, not the URI MIME type.
check_clippath() {
  clippath "$@" > "$CLIP_STDOUT"
  cmp "$CLIP_DATA" "$fixture/expected"
  cmp "$CLIP_ARGS" <(printf '%s\0' --type 'text/plain;charset=utf-8')
  [[ ! -s "$CLIP_STDOUT" ]]
}
printf '%s' "$PWD" > "$fixture/expected"
check_clippath
check_clippath .
printf '%s/README.md' "$PWD" > "$fixture/expected"
check_clippath README.md
check_clippath "$PWD/README.md"
check_clippath symlink
PATH="$fixture/minimal:$repo/bin" clippath README.md > "$CLIP_STDOUT"
cmp "$CLIP_DATA" "$fixture/expected"
cmp "$CLIP_ARGS" <(printf '%s\0' --type 'text/plain;charset=utf-8')
[[ ! -s "$CLIP_STDOUT" ]]
ln -s 'dir space' dirlink
printf '%s/dir space' "$PWD" > "$fixture/expected"
check_clippath dirlink
check_clippath 'dir space'
printf '%s\n%s' "$PWD/main.pdf" "$PWD/abstract.pdf" > "$fixture/expected"
check_clippath main.pdf abstract.pdf
printf '%s\n%s' "$PWD/abstract.pdf" "$PWD/main.pdf" > "$fixture/expected"
(export LC_ALL=C; check_clippath *.pdf)
export CLIP_PATH_SPECIAL=$'日本語 #?%\047\042\t\n' CLIP_PATH_RAW=$'raw-\x80\xff\xc3(\n\n'
printf '%s\n%s\n%s\n%s' "$PWD/-leading" "$PWD/$CLIP_PATH_SPECIAL" "$PWD/dir space" "$PWD/$CLIP_PATH_RAW" > "$fixture/expected"
check_clippath '-leading' "$CLIP_PATH_SPECIAL" 'dir space' "$CLIP_PATH_RAW"
# Failed validation or copy must preserve the previous clipboard contents.
ln -s nonexistent dangling
for invalid in '' nonexistent dangling; do
  expect_status 1 clippath README.md "$invalid" > "$CLIP_STDOUT"
  [[ ! -s "$CLIP_STDOUT" ]]
  cmp "$CLIP_DATA" "$fixture/expected"
  cmp "$CLIP_ARGS" <(printf '%s\0' --type 'text/plain;charset=utf-8')
done
CLIP_FAIL=7 expect_status 7 clippath README.md > "$CLIP_STDOUT"
[[ ! -s "$CLIP_STDOUT" ]]
cmp "$CLIP_DATA" "$fixture/expected"
# The PTY fixture checks the exact OSC 52 payload and absence of stdout.
TERM=xterm-256color script -qefc 'PATH="$CLIP_NO_WL" clippath "-leading" "$CLIP_PATH_SPECIAL" "dir space" "$CLIP_PATH_RAW" > "$CLIP_STDOUT"' /dev/null </dev/null > "$fixture/osc"
LC_ALL=C grep -aoE $'\033]52;c;[A-Za-z0-9+/=]*\a' "$fixture/osc" > "$fixture/sequences"
mapfile -t sequences < "$fixture/sequences"
[[ "${#sequences[@]}" == 1 ]]
encoded="${sequences[0]#$'\033]52;c;'}"
encoded="${encoded%$'\a'}"
printf '%s' "$encoded" | base64 --decode > "$fixture/decoded"
cmp "$fixture/decoded" "$fixture/expected"
[[ ! -s "$CLIP_STDOUT" ]]
cmp "$CLIP_DATA" "$fixture/expected"
if TERM=xterm-256color script -qefc 'PATH="$CLIP_NO_WL" clippath README.md nonexistent > "$CLIP_STDOUT"' /dev/null </dev/null > "$fixture/osc"; then exit 1; fi
! LC_ALL=C grep -aqF $'\033]52;c;' "$fixture/osc" || exit 1
[[ ! -s "$CLIP_STDOUT" ]]
expect_status 1 setsid --wait env PATH="$CLIP_NO_WL" clippath README.md > "$CLIP_STDOUT" 2> "$fixture/error"
[[ ! -s "$CLIP_STDOUT" ]]
grep -Fq 'controlling terminal' "$fixture/error"
for shell in bash zsh; do
  if ! command -v "$shell" >/dev/null 2>&1; then continue; fi
  "$shell" -c 'clippath README.md' > "$CLIP_STDOUT"
  cmp "$CLIP_DATA" <(printf '%s/README.md' "$PWD")
  [[ ! -s "$CLIP_STDOUT" ]]
done
printf 'clippath path text and OSC 52 checks passed\n'

# Verify the package declarations and the actual keymap without Python.
! grep -Eq '^[[:space:]]*"apt:(wl-clipboard|python3)"[[:space:]]*=' "$repo/.config/mise/config.toml" || exit 1
awk '
  /^\[/ { section=$0 }
  section=="[bootstrap.packages]" && $0=="\"apt:wl-clipboard\" = \"latest\"" { found++ }
  END { exit !(found==1) }
' "$repo/.config/mise/config.host.toml"
awk '
  /^\[/ { section=$0 }
  section=="[[mgr.prepend_keymap]]" && $0=="on = \"<C-y>\"" {
    if (getline && $0=="run = \"shell -- clipfile %s\"") found++
  }
  END { exit !(found==1) }
' "$repo/.config/yazi/keymap.toml"
[[ ! -e "$repo/bin/fcopy" && ! -L "$repo/bin/fcopy" ]]
printf 'clipboard text, OSC 52, URI and configuration checks passed\n'

# Actual Yazi key handling with a fake wl-copy; no Wayland session is required.
if [[ -n "${1:-}" ]]; then
  export CLIP_YAZI="$1" CLIP_YAZI_DIR="$fixture/yazi-files"
  export YAZI_CONFIG_HOME="$fixture/yazi-config" XDG_RUNTIME_DIR="$fixture/runtime"
  export XDG_CACHE_HOME="$fixture/cache" XDG_STATE_HOME="$fixture/state"
  mkdir -p "$CLIP_YAZI_DIR" "$YAZI_CONFIG_HOME" "$XDG_RUNTIME_DIR"
  chmod 700 "$XDG_RUNTIME_DIR"
  cp -- "$repo/.config/yazi/keymap.toml" "$YAZI_CONFIG_HOME/keymap.toml"
  touch -- "$CLIP_YAZI_DIR/a-first.txt" "$CLIP_YAZI_DIR/b second.txt" "$CLIP_YAZI_DIR/c-third.txt"
  "$CLIP_YAZI" --version
  transcript="$fixture/yazi-tty.log"
  : > "$transcript"
  rm -f -- "$CLIP_DATA"
  wait_for() {
    local i
    for ((i=0; i<200; i++)); do
      if "$@"; then return 0; fi
      sleep 0.05
    done
    printf 'Timed out waiting for Yazi: %s\n' "$*" >&2
    return 1
  }
  check_uris() {
    [[ -f "$CLIP_DATA" ]] || return 1
    cmp -s "$CLIP_DATA" <(printf '%s\r\n' "$@") ||
      { [[ "$#" == 2 ]] && cmp -s "$CLIP_DATA" <(printf '%s\r\n' "$2" "$1"); }
  }
  send_keys() {
    wait_for grep -aFq 'a-first.txt' "$transcript" || return
    printf '\031' # Ctrl+Y with no selection: hovered item.
    wait_for check_uris "file://$CLIP_YAZI_DIR/a-first.txt" 2>/dev/null || return
    printf ' '
    sleep 0.1
    printf ' '
    sleep 0.1
    printf '\031' # Two selected items, not the third hovered item.
    wait_for check_uris "file://$CLIP_YAZI_DIR/a-first.txt" "file://$CLIP_YAZI_DIR/b%20second.txt" 2>/dev/null || return
    printf 'q'
  }
  mkfifo "$fixture/yazi.input"
  exec 9<>"$fixture/yazi.input"
  send_keys >&9 &
  sender=$!
  status=0
  TERM=xterm-256color timeout 40s script -qefc 'stty rows 30 cols 120; "$CLIP_YAZI" "$CLIP_YAZI_DIR/a-first.txt"' "$transcript" <&9 9>&- || status=$?
  sender_status=0
  wait "$sender" || sender_status=$?
  exec 9>&-
  [[ "$status" == 0 && "$sender_status" == 0 ]]
  cmp "$CLIP_ARGS" <(printf '%s\0' --type text/uri-list)
  printf 'Yazi Ctrl+Y hovered and multiple selection checks passed\n'
fi
printf 'clipboard checks passed\n'
