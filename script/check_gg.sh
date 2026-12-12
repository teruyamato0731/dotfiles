#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
export GG_SCRIPT="$repo/bin/gg" GG_REAL_FZF="${1:-}"
export GG_LOG="$fixture/log" GG_PREVIEW="$fixture/preview"
export GG_MODE=select GG_ALL=false GG_QUERY='' GG_SELECTED=owner/second
export GH_FORCE_TTY=1 PATH="$fixture/bin:$PATH"
unset FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE
mkdir -p "$fixture/bin"

# Use real jq with the supplied filter. Only --all returns the second page.
cat > "$fixture/bin/gh" <<'GH'
#!/usr/bin/env bash
set -euo pipefail
case "$1" in
  api)
    shift
    all=false
    if [[ "${1:-}" == --paginate ]]; then all=true; shift; fi
    [[ "$all" == "$GG_ALL" ]]
    printf 'api %s\n' "$all" >> "$GG_LOG"
    [[ "$#" == 9 && "$1" == -X && "$2" == GET && "$3" == /user/repos && "$4" == -F && "$5" == sort=updated && "$6" == -F && "$7" == per_page=100 && "$8" == --jq ]]
    filter="$9"
    [[ "$GG_MODE" != empty ]] || exit 0
    jq -r "$filter" <<'PAGE1'
[{"full_name":"owner/first","clone_url":"https://github.com/owner/first.git","description":null,"language":null,"visibility":"private","default_branch":"main","updated_at":"2026-01-02T03:04:05Z","stargazers_count":0,"archived":false},{"full_name":"owner/second","clone_url":"https://github.com/owner/second.git","description":"日本語\tline\n\"quote\" $(touch SHOULD_NOT_EXIST) \u001b[31m\u007f\u0085","language":"C++","visibility":"public","default_branch":"dev","updated_at":"2026-01-01T00:00:00Z","stargazers_count":42,"archived":true}]
PAGE1
    [[ "$GG_MODE" != api-error ]] || exit 7
    if $all; then
      jq -r "$filter" <<'PAGE2'
[{"full_name":"owner/older","clone_url":"https://github.com/owner/older.git","description":"old","language":"Shell"}]
PAGE2
    fi
    printf 'pages-complete\n' >> "$GG_LOG" ;;
  repo)
    [[ "$#" == 3 && "$2" == view ]]
    if [[ "$GG_MODE" == real-* ]]; then
      [[ "$3" == owner/first ]]
    else
      [[ "$3" == "$GG_SELECTED" ]]
    fi
    [[ ! -v GH_FORCE_TTY && "$NO_COLOR" == 1 && "$GH_PAGER" == cat ]]
    [[ ! -t 0 && ! -t 1 && ! -t 2 ]]
    if read -r unexpected; then exit 99; fi
    printf 'view %s\n' "$3" >> "$GG_LOG"
    if [[ "$GG_MODE" == readme-error || "$GG_MODE" == real-error ]]; then
      printf 'GG README request failed\n' >&2
      exit 7
    fi
    printf 'GG README START\n'
    for ((i=1; i<=60; i++)); do printf 'README line %03d\n' "$i"; done
    printf 'GG README END\n' ;;
  *) exit 99 ;;
esac
GH
cat > "$fixture/bin/ghq" <<'GHQ'
#!/usr/bin/env bash
set -euo pipefail
[[ "$#" == 2 && "$1" == get && "$2" == "https://github.com/$GG_SELECTED.git" ]]
printf 'clone %s\n' "$2" >> "$GG_LOG"
[[ "$GG_MODE" != clone-error ]] || exit 9
GHQ
cat > "$fixture/bin/fzf" <<'FZF'
#!/usr/bin/env bash
set -euo pipefail
[[ "$(tail -n1 "$GG_LOG")" == pages-complete ]]
printf 'fzf\n' >> "$GG_LOG"
if [[ "$GG_MODE" == real-* ]]; then
  exec "$GG_REAL_FZF" "$@" --sync --no-height --no-select-1 --no-sort \
    --layout=reverse --preview-window=right:50%
fi
mapfile -t rows
if $GG_ALL; then [[ "${#rows[@]}" == 3 ]]; else [[ "${#rows[@]}" == 2 ]]; fi
preview= binding= query=
while (( $# )); do
  case "$1" in
    --query) query="$2"; shift ;;
    --preview) preview="$2"; shift ;;
    --bind) binding="$2"; shift ;;
  esac
  shift
done
[[ "$query" == "$GG_QUERY" ]]
case "$GG_MODE" in cancel) exit 130 ;; error) exit 2 ;; esac
selected_url=
for row in "${rows[@]}"; do
  IFS=$'\t' read -r name url payload <<< "$row"
  printf -v quoted '%q' "$payload"
  bash -c "${preview//\{3\}/$quoted}" >> "$GG_PREVIEW"
  bash -c "${preview//\{3\}/$quoted}" >/dev/null
  if [[ "$name" == "$GG_SELECTED" ]]; then selected_url="$url"; fi
done
[[ "$(cat "$GG_LOG")" == "$(printf 'api %s\npages-complete\nfzf' "$GG_ALL")" ]]
[[ -n "$selected_url" && "$binding" == ctrl-r:preview\(*\) ]]
command="${binding#ctrl-r:preview(}"
command="${command%)}"
printf -v quoted '%q' "$GG_SELECTED"
status=0
bash -c "${command//\{1\}/$quoted}" > "$GG_PREVIEW.readme" 2>&1 || status=$?
if [[ "$GG_MODE" == readme-error ]]; then
  [[ "$status" == 7 ]]
  grep -Fq 'GG README request failed' "$GG_PREVIEW.readme"
else
  [[ "$status" == 0 ]]
  grep -Fq 'GG README END' "$GG_PREVIEW.readme"
fi
# A subsequent ordinary preview must not call gh again.
IFS=$'\t' read -r name url payload <<< "${rows[0]}"
printf -v quoted '%q' "$payload"
bash -c "${preview//\{3\}/$quoted}" >/dev/null
[[ "$(cat "$GG_LOG")" == "$(printf 'api %s\npages-complete\nfzf\nview %s' "$GG_ALL" "$GG_SELECTED")" ]]
printf '%s\n' "$selected_url"
FZF
chmod +x "$fixture/bin/"{gh,ghq,fzf}
cd "$fixture"
bash -n "$GG_SCRIPT"

expect_success() {
  : > "$GG_LOG"
  "$GG_SCRIPT" "$@"
  [[ "$(cat "$GG_LOG")" == "$(printf 'api %s\npages-complete\nfzf\nview %s\nclone https://github.com/%s.git' "$GG_ALL" "$GG_SELECTED" "$GG_SELECTED")" ]]
}
expect_success
GG_QUERY=second expect_success second
GG_ALL=true expect_success --all
GG_ALL=true GG_QUERY=older GG_SELECTED=owner/older expect_success --all older
GG_MODE=readme-error expect_success
for expected in 'owner/first' 'Description: "(none)"' 'Language: (none)' 'Visibility: private' 'owner/second' '日本語\tline\n\"quote\"' '$(touch SHOULD_NOT_EXIST)' 'Visibility: public' 'Language: C++' 'Default branch: dev' 'Updated: 2026-01-01T00:00:00Z' 'Stars: 42' 'Archived: true' 'owner/older'; do
  grep -F -- "$expected" "$GG_PREVIEW" >/dev/null
done
if LC_ALL=C grep -q $'\e\|\x7f' "$GG_PREVIEW"; then exit 1; fi
test ! -e SHOULD_NOT_EXIST

expect_exit() {
  local expected="$1" status=0
  shift
  : > "$GG_LOG"
  "$GG_SCRIPT" "$@" || status=$?
  [[ "$status" == "$expected" ]]
}
GG_MODE=api-error expect_exit 7
[[ "$(cat "$GG_LOG")" == 'api false' ]]
GG_ALL=true GG_MODE=api-error expect_exit 7 --all
[[ "$(cat "$GG_LOG")" == 'api true' ]]
GG_MODE=empty expect_exit 0
[[ "$(cat "$GG_LOG")" == 'api false' ]]
for mode in cancel error; do
  status=130
  [[ "$mode" != error ]] || status=2
  GG_MODE="$mode" expect_exit "$status"
  [[ "$(cat "$GG_LOG")" == $'api false\npages-complete\nfzf' ]]
done
GG_MODE=clone-error expect_exit 9
[[ "$(tail -n1 "$GG_LOG")" == 'clone https://github.com/owner/second.git' ]]

if [[ -n "$GG_REAL_FZF" ]]; then
  [[ "$("$GG_REAL_FZF" --version)" == 0.75.0* ]]
  transcript="$fixture/tty.log"
  wait_for() {
    local marker="$1" i
    for ((i=0; i<200; i++)); do
      if grep -aFq -- "$marker" "$transcript" 2>/dev/null; then return 0; fi
      sleep 0.05
    done
    printf 'Missing terminal marker: %s\n' "$marker" >&2
    return 1
  }
  send_keys() {
    wait_for 'Visibility: private' || return
    printf '\022' # Ctrl+R
    if [[ "$GG_MODE" == real-error ]]; then
      wait_for 'GG README request failed' || return
      printf '\033' # Esc
    else
      wait_for 'GG README START' || return
      if [[ "$GG_MODE" == real-interrupt ]]; then
        printf '\003' # Ctrl+C
        return
      fi
      # The last line must be off screen before scrolling.
      if grep -aFq 'GG README END' "$transcript"; then return 1; fi
      for ((i=0; i<60; i++)); do printf '\033[1;2B'; done # Shift+Down
      wait_for 'GG README END' || return
      printf '\016' # Ctrl+N: next candidate
      wait_for 'Stars: 42' || return
      printf '\r' # Enter: clone the second candidate
    fi
  }
  for mode in real-select real-error real-interrupt; do
    export GG_MODE="$mode"
    : > "$GG_LOG"
    : > "$transcript"
    printf 'Testing gg with actual fzf: %s\n' "$mode"
    # Keep the input stream open until script exits. Closing it immediately
    # after a lone Esc can make script inject EOF while fzf is still parsing
    # the escape key. A read/write FIFO avoids this PTY-driver interference.
    input="$fixture/tty.input"
    mkfifo "$input"
    exec 9<>"$input"
    send_keys >&9 &
    sender=$!
    status=0
    TERM=xterm-256color timeout 35s script -qefc 'stty rows 30 cols 100; "$GG_SCRIPT"' "$transcript" <&9 9>&- || status=$?
    sender_status=0
    wait "$sender" || sender_status=$?
    exec 9>&-
    rm -- "$input"
    printf 'gg PTY result (%s): fzf=%d sender=%d\n' "$mode" "$status" "$sender_status"
    [[ "$sender_status" == 0 ]]
    expected=$'api false\npages-complete\nfzf\nview owner/first'
    case "$mode" in
      real-select)
        [[ "$status" == 0 ]]
        grep -aFq 'GG README END' "$transcript"
        grep -aFq 'Stars: 42' "$transcript"
        expected+=$'\nclone https://github.com/owner/second.git' ;;
      real-error)
        [[ "$status" == 130 ]]
        grep -aFq 'GG README request failed' "$transcript" ;;
      real-interrupt)
        [[ "$status" == 130 ]]
        grep -aFq 'GG README START' "$transcript" ;;
    esac
    [[ "$(cat "$GG_LOG")" == "$expected" ]]
  done
  printf 'fzf 0.75.0 gg README preview, scroll, focus and abort checks passed\n'
fi
printf 'gg checks passed\n'
