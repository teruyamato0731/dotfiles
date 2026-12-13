#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
export RGF_SCRIPT="$repo/bin/rgf" RGF_REAL_RG="${1:-$(command -v rg)}"
export RGF_REAL_FZF="${2:-}" RGF_REAL_BAT="${3:-}"
export RGF_CODE_LOG="$fixture/code.log" RGF_BAT_LOG="$fixture/bat.log"
export RGF_WIDTH_LOG="$fixture/width.log" RGF_TTY="$fixture/tty.path"
export PATH="$fixture/bin:$PATH" RGF_MODE=mock RGF_QUERY='two words'
unset FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE RIPGREP_CONFIG_PATH FZF_PREVIEW_COLUMNS
mkdir -p "$fixture/bin" "$fixture/work"

cat > "$fixture/bin/rg" <<'RG'
#!/usr/bin/env bash
set -euo pipefail
printf 'rg\n' >> "$RGF_SEARCH_LOG"
[[ "$1" == --json && "$2" == --line-buffered ]]
exec "$RGF_REAL_RG" "$@"
RG
cat > "$fixture/bin/bat" <<'BAT'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\0' "$@" > "$RGF_BAT_LOG"
if [[ "${RGF_WIDTH_TEST:-}" == true ]]; then
  # Validate the real fzf environment and actual bat output for the long ASCII line.
  width="${FZF_PREVIEW_COLUMNS:?missing preview width}"
  [[ "$4" == "--terminal-width=$width" && "$5" == --wrap=character ]]
  output="$(mktemp "${RGF_WIDTH_LOG}.XXXXXX")"
  trap 'rm -f -- "$output"' EXIT
  "$RGF_REAL_BAT" "$@" > "$output"
  sed -E $'s/\x1b\\[[0-?]*[ -/]*[@-~]//g' "$output" |
    awk -v width="$width" '
      /X+/ { match($0, /X+/); total += RLENGTH; chunks++; if (RLENGTH > width) bad=1 }
      END { exit !(total == 240 && chunks > 1 && !bad) }
    '
  printf '%s\n' "$width" >> "$RGF_WIDTH_LOG"
  cat -- "$output"
  exit 0
fi
if [[ -n "$RGF_REAL_BAT" ]]; then exec "$RGF_REAL_BAT" "$@"; fi
cat -- "${@: -1}"
BAT
cat > "$fixture/bin/code" <<'CODE'
#!/usr/bin/env bash
printf '%s\0' "$@" > "$RGF_CODE_LOG"
CODE
cat > "$fixture/bin/fzf" <<'FZF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$RGF_MODE" == real ]]; then
  exec "$RGF_REAL_FZF" "$@" --no-height --layout=reverse
fi
query= start= change= preview= open= display=false
while (( $# )); do
  case "$1" in
    --query) query="$2"; shift ;;
    --with-nth=4) display=true ;;
    --preview) preview="$2"; shift ;;
    --preview-window) [[ "$2" == 'right,50%,+{2}-2,~3' ]]; shift ;;
    --bind)
      case "$2" in
        start:reload\(*) start="${2#start:reload(}"; start="${start%)}" ;;
        change:reload\(*) change="${2#change:reload(}"; change="${change%)}" ;;
        ctrl-o:become\(*) open="${2#ctrl-o:become(}"; open="${open%)}" ;;
      esac
      shift ;;
  esac
  shift
done
[[ "$query" == "$RGF_QUERY" && "$display" == true ]]
[[ "$start" == 'rgf_search {q}' && "$change" == 'sleep 0.1; rgf_search {q}' ]]
[[ "$preview" == 'rgf_preview {1} {2}' && "$open" == 'rgf_open {1} {2} {3}' ]]
export RGF_SEARCH_LOG
# Exercise the actual exported functions through the same Bash shell as fzf.
bash -c 'rgf_search "$1"' bash "$query" > "$RGF_OUTPUT"
[[ -s "$RGF_OUTPUT" ]]
: > "$RGF_SEARCH_LOG"
output="$(rgf_search '')"
[[ -z "$output" && ! -s "$RGF_SEARCH_LOG" ]]
output="$(rgf_search 'NO_SUCH_MATCH_123')"
[[ -z "$output" ]]
status=0
rgf_search '[' > "$RGF_OUTPUT" 2> "$RGF_ERROR" || status=$?
[[ "$status" == 2 && ! -s "$RGF_OUTPUT" && -s "$RGF_ERROR" ]]
[[ "$(rgf_search 'two words' | wc -l)" == 1 ]]
[[ "$(rgf_search 'needle' | wc -l)" == 2 ]]
[[ "$(rgf_search 'Needle' | wc -l)" == 1 ]]
[[ "$(rgf_search 'N(e|E)edle' | wc -l)" == 1 ]]
[[ "$(rgf_search 'hidden-marker' | wc -l)" == 1 ]]
[[ "$(rgf_search '-query-marker' | wc -l)" == 1 ]]
rgf_search 'path-marker' > "$RGF_OUTPUT"
[[ "$(wc -l < "$RGF_OUTPUT")" == 8 ]]
count=0
while IFS=$'\t' read -r encoded line column display_text; do
  [[ "$line" == 2 && "$column" == 4 && "$display_text" == *'path-marker'* ]]
  file="$(rgf_decode "$encoded")"; file="${file%.}"
  [[ -f "$file" ]]
  # Exactly 4 fields, no injected rows, and only authored ANSI color codes.
  [[ "$display_text" != *$'\t'* && "$display_text" != *$'\n'* ]]
  rgf_preview "$encoded" "$line" > "$RGF_OUTPUT.preview"
  cmp "$RGF_BAT_LOG" <(printf '%s\0' --style=header,grid,numbers --color=always --paging=never --terminal-width=80 --wrap=character --highlight-line 2 -- "$file")
  FZF_PREVIEW_COLUMNS=42 rgf_preview "$encoded" "$line" > "$RGF_OUTPUT.preview.narrow"
  cmp "$RGF_BAT_LOG" <(printf '%s\0' --style=header,grid,numbers --color=always --paging=never --terminal-width=42 --wrap=character --highlight-line 2 -- "$file")
  sed -E $'s/\x1b\\[[0-?]*[ -/]*[@-~]//g' "$RGF_OUTPUT.preview" | grep -aF 'path-marker' >/dev/null
  # Run open in a subprocess because it replaces its shell with code.
  bash -c 'rgf_open "$@"' bash "$encoded" "$line" "$column"
  if [[ "$file" == *:* ]]; then
    cmp "$RGF_CODE_LOG" <(printf '%s\0' -- "$file")
  else
    cmp "$RGF_CODE_LOG" <(printf '%s\0' -g "$file:2:4")
  fi
  count=$((count+1))
done < "$RGF_OUTPUT"
[[ "$count" == 8 ]]
# The raw ESC from source data must be escaped; do not strip our color codes.
rgf_search 'control-marker' > "$RGF_OUTPUT"
[[ "$(wc -l < "$RGF_OUTPUT")" == 1 ]]
[[ "$(cat "$RGF_OUTPUT")" != *$'\e[31m'* ]]
[[ "$(cat "$RGF_OUTPUT")" == *'\u001b[31m'* ]]
# Non-UTF-8 paths are supported via rg's bytes field.
rgf_search 'raw-byte-marker' > "$RGF_OUTPUT"
IFS=$'\t' read -r encoded line column display_text < "$RGF_OUTPUT"
file="$(rgf_decode "$encoded")"; file="${file%.}"
[[ "$file" == $'./byte-\xff' && "$display_text" == *'<base64:'* ]]
printf 'rgf mock selection checks passed\n'
FZF
chmod +x "$fixture/bin/"{rg,bat,code,fzf}
export RGF_SEARCH_LOG="$fixture/search.log" RGF_OUTPUT="$fixture/results" RGF_ERROR="$fixture/error"
cd "$fixture/work"
printf 'two words\n' > multi.txt
printf 'Needle\n' > upper.txt
printf 'needle\n' > lower.txt
printf 'hidden-marker\n' > .hidden
for dir in .git build install .venv node_modules Debug Release; do
  mkdir "$dir"
  printf 'hidden-marker\n' > "$dir/ignored.txt"
done
printf '%s\n' '-query-marker' > query.txt
for file in 'normal.txt' 'space name' 'colon:42' '日本語' "quote'\"" $'tab\tname' $'line\nend\n' '-leading'; do
  printf 'first\nxx path-marker\n' > "$file"
done
printf 'control-marker\t\033[31m\r\n' > $'control-\033[31m'
printf 'raw-byte-marker\n' > $'byte-\xff'
# Separate marker for the PTY test, and a unique ordinary goto target.
printf 'first\nxx recovery-marker\n' > recover.txt
printf 'first\nxx colon-open-marker\n' > 'open:42.txt'
special_file=$'./open-special \'\t\n'
printf 'first\nxx special-open-marker\n' > "$special_file"
printf 'width-marker\n%0240d\n' 0 | tr '0' X > width.txt
bash -n "$RGF_SCRIPT"
"$RGF_SCRIPT" two words

if [[ -n "$RGF_REAL_FZF" ]]; then
  fzf_version="$("$RGF_REAL_FZF" --version)"
  rg_version="$("$RGF_REAL_RG" --version)"
  rg_version="${rg_version%%$'\n'*}"
  bat_version="$("$RGF_REAL_BAT" --version)"
  printf 'rgf test tools: %s; %s; %s\n' "$fzf_version" "$rg_version" "$bat_version"
  [[ "$fzf_version" == 0.75.0 || "$fzf_version" == '0.75.0 '* ]]
  [[ "$rg_version" == 'ripgrep 16.0.0' || "$rg_version" == 'ripgrep 16.0.0 ('*')' ]]
  [[ "$bat_version" == 'bat 0.26.1' || "$bat_version" == 'bat 0.26.1 ('*')' ]]
  export RGF_MODE=real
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
  wait_width() {
    local low="$1" high="$2" i
    for ((i=0; i<200; i++)); do
      if awk -v low="$low" -v high="$high" '$1 >= low && $1 <= high { found=1 } END { exit !found }' "$RGF_WIDTH_LOG"; then
        return 0
      fi
      sleep 0.05
    done
    printf 'Missing preview width in %s..%s\n' "$low" "$high" >&2
    cat -- "$RGF_WIDTH_LOG" >&2
    return 1
  }
  send_keys() {
    wait_for 'Ctrl-O: open in code' || return
    if [[ "$mode" == width ]]; then
      wait_width 50 60 || return
      printf '\037' # Ctrl+/: right -> down
      wait_width 110 120 || return
      # Change the PTY's actual window size, which sends SIGWINCH to fzf.
      stty -F "$(<"$RGF_TTY")" rows 30 cols 160 || return
      wait_width 150 160 || return
      printf '\037' # down -> hidden
      sleep 0.2
      printf '\037' # hidden -> right, at the new terminal size
      wait_width 70 80 || return
      printf '\033'
      return
    elif [[ "$mode" == recovery ]]; then
      printf '['
      wait_for 'Command failed' || return
      printf '\025recovery-marker' # Ctrl+U, then a valid query.
      wait_for 'recover.txt' || return
    elif [[ "$mode" == colon ]]; then
      wait_for 'open:42.txt' || return
    else
      wait_for 'open-special' || return
    fi
    printf '\017' # Ctrl+O
  }
  for mode in recovery colon special width; do
    : > "$transcript"
    rm -f -- "$RGF_CODE_LOG"
    export RGF_QUERY=''
    if [[ "$mode" == colon ]]; then RGF_QUERY=colon-open-marker; fi
    if [[ "$mode" == special ]]; then RGF_QUERY=special-open-marker; fi
    export RGF_WIDTH_TEST=false
    if [[ "$mode" == width ]]; then
      RGF_QUERY=width-marker
      RGF_WIDTH_TEST=true
      : > "$RGF_WIDTH_LOG"
    fi
    input="$fixture/tty.input"
    mkfifo "$input"
    exec 9<>"$input"
    send_keys >&9 &
    sender=$!
    status=0
    TERM=xterm-256color timeout 35s script -qefc 'stty rows 30 cols 120; tty > "$RGF_TTY"; "$RGF_SCRIPT" "$RGF_QUERY"' "$transcript" <&9 9>&- || status=$?
    sender_status=0
    wait "$sender" || sender_status=$?
    exec 9>&-
    rm -- "$input"
    printf 'rgf PTY result (%s): fzf=%d sender=%d\n' "$mode" "$status" "$sender_status"
    [[ "$sender_status" == 0 ]]
    if [[ "$mode" == width ]]; then
      [[ "$status" == 130 && ! -e "$RGF_CODE_LOG" ]]
      printf 'rgf preview widths (right, down, resized down, right):\n'
      cat -- "$RGF_WIDTH_LOG"
      continue
    fi
    [[ "$status" == 0 ]]
    if [[ "$mode" == recovery ]]; then
      cmp "$RGF_CODE_LOG" <(printf '%s\0' -g './recover.txt:2:4')
    elif [[ "$mode" == colon ]]; then
      cmp "$RGF_CODE_LOG" <(printf '%s\0' -- './open:42.txt')
    else
      cmp "$RGF_CODE_LOG" <(printf '%s\0' -g "$special_file:2:4")
    fi
  done
  printf 'fzf 0.75.0 rgf recovery, open and preview width checks passed\n'
fi
printf 'rgf checks passed\n'
