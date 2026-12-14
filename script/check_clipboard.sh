#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
export CLIP_DATA="$fixture/data" CLIP_ARGS="$fixture/args" CLIP_INPUT="$fixture/input"
export CLIP_STDOUT="$fixture/stdout" CLIP_FAIL=0
mkdir -p "$fixture/bin" "$fixture/no-wl" "$fixture/no-python" "$fixture/work"
python_bin="$(command -v python3)"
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
for tool in bash base64 tee python3; do
  ln -s -- "$(command -v "$tool")" "$fixture/no-wl/$tool"
done
ln -s -- "$(command -v bash)" "$fixture/no-python/bash"
ln -s -- "$fixture/bin/wl-copy" "$fixture/no-python/wl-copy"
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
WAYLAND_DISPLAY= XDG_SESSION_TYPE= WAYLAND_SOCKET=3 clip < "$CLIP_INPUT"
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
  "$python_bin" - "$fixture/osc" "$CLIP_INPUT" <<'PY'
import base64
import pathlib
import re
import sys

output, original = (pathlib.Path(p).read_bytes() for p in sys.argv[1:])
encoded = re.findall(rb"\x1b\]52;c;([A-Za-z0-9+/=]*)\x07", output)
assert len(encoded) == 1 and base64.b64decode(encoded[0], validate=True) == original
assert b"\n" not in encoded[0]
PY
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
touch -- 'README.md' 'main.pdf' 'abstract.pdf' '-leading' $'日本語 #?%\047\042\t\n'
ln -s README.md symlink
fcopy README.md
printf 'file://%s/README.md\r\n' "$PWD" > "$fixture/expected"
cmp "$CLIP_DATA" "$fixture/expected"
cmp "$CLIP_ARGS" <(printf '%s\0' --type text/uri-list)
fcopy main.pdf abstract.pdf 'dir space' . '-leading' $'日本語 #?%\047\042\t\n' symlink
printf 'file://%s/main.pdf\r\nfile://%s/abstract.pdf\r\nfile://%s/dir%%20space\r\nfile://%s\r\nfile://%s/-leading\r\nfile://%s/%%E6%%97%%A5%%E6%%9C%%AC%%E8%%AA%%9E%%20%%23%%3F%%25%%27%%22%%09%%0A\r\nfile://%s/README.md\r\n' \
  "$PWD" "$PWD" "$PWD" "$PWD" "$PWD" "$PWD" "$PWD" > "$fixture/expected"
cmp "$CLIP_DATA" "$fixture/expected"
expect_status 2 fcopy
expect_status 1 fcopy README.md nonexistent
expect_status 1 fcopy ''
mkfifo fifo
expect_status 1 fcopy fifo
expect_status 127 env PATH="$CLIP_NO_WL" fcopy README.md
expect_status 127 env PATH="$fixture/no-python:$repo/bin" fcopy README.md
CLIP_FAIL=7 expect_status 7 fcopy README.md
cmp "$CLIP_DATA" "$fixture/expected"
# Verify the actual configuration and package declarations.
"$python_bin" - "$repo" <<'PY'
import pathlib
import sys
import tomllib

root = pathlib.Path(sys.argv[1])
def load(path):
    return tomllib.loads((root / path).read_text())
base = load('.config/mise/config.toml')['bootstrap']['packages']
host = load('.config/mise/config.host.toml')['bootstrap']['packages']
assert 'apt:wl-clipboard' not in base and host['apt:wl-clipboard'] == 'latest'
assert base['apt:python3'] == 'latest'
keys = load('.config/yazi/keymap.toml')['mgr']['prepend_keymap']
assert [k['run'] for k in keys if k['on'] == '<C-y>'] == ['shell -- fcopy %s']
PY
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
    "$python_bin" - "$CLIP_DATA" "$@" <<'PY'
import pathlib
import sys

try:
    data = pathlib.Path(sys.argv[1]).read_bytes()
except FileNotFoundError:
    sys.exit(1)
expected = [(pathlib.Path(p).resolve().as_uri() + '\r\n').encode('ascii') for p in sys.argv[2:]]
assert sorted(data.splitlines(keepends=True)) == sorted(expected)
PY
  }
  send_keys() {
    wait_for grep -aFq 'a-first.txt' "$transcript" || return
    printf '\031' # Ctrl+Y with no selection: hovered item.
    wait_for check_uris "$CLIP_YAZI_DIR/a-first.txt" 2>/dev/null || return
    printf ' '
    sleep 0.1
    printf ' '
    sleep 0.1
    printf '\031' # Two selected items, not the third hovered item.
    wait_for check_uris "$CLIP_YAZI_DIR/a-first.txt" "$CLIP_YAZI_DIR/b second.txt" 2>/dev/null || return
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
