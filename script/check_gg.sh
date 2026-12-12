#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
export GG_SCRIPT="$repo/bin/gg" GG_REAL_FZF="${1:-}"
export GG_LOG="$fixture/log" GG_PREVIEW="$fixture/preview"
export GG_MODE=select GG_ALL=false GG_QUERY='' GG_SELECTED=owner/second
export PATH="$fixture/bin:$PATH"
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
    [[ "$#" == 3 && "$2" == view && "$3" == "$GG_SELECTED" ]]
    [[ "$GH_PAGER" == less && "$LESS" == -R ]]
    printf 'view %s\n' "$3" >> "$GG_LOG"
    if [[ "$GG_MODE" == real-error ]]; then
      printf 'Simulated gh failure\n' >&2
      exit 7
    elif [[ "$GG_MODE" == real ]]; then
      [[ -t 0 && -t 1 && -t 2 ]]
      printf 'GG README short fixture\n' | "$GH_PAGER"
      printf 'pager-done\n' >> "$GG_LOG"
    fi ;;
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
if [[ "$GG_MODE" == real* ]]; then
  exec "$GG_REAL_FZF" "$@" --sync --no-height --no-preview --no-select-1 \
    --bind 'start:trigger(ctrl-r)+accept'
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
[[ -n "$selected_url" ]]
command="${binding#ctrl-r:execute(}"
command="${command%)}"
printf -v quoted '%q' "$GG_SELECTED"
bash -c "${command//\{1\}/$quoted}"
printf '%s\n' "$selected_url"
FZF
chmod +x "$fixture/bin/"{gh,ghq,fzf}
# Non-interactive mock checks do not need a pager binary. CI's actual fzf
# checks below require the existing system less, not this stub.
if [[ -z "$GG_REAL_FZF" ]]; then
  printf '#!/usr/bin/env bash\nexit 99\n' > "$fixture/bin/less"
  chmod +x "$fixture/bin/less"
fi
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
  command -v less >/dev/null
  less --version
  transcript="$fixture/tty.log"
  # Wait until less has displayed the short README (or the error prompt).
  # Send the real key through the PTY only then, and verify fzf subsequently
  # accepts the candidate. The outer timeout also catches a stalled pager.
  send_key() {
    local marker="$1" key="$2" i
    for ((i=0; i<200; i++)); do
      if grep -aFq -- "$marker" "$transcript" 2>/dev/null; then
        if grep -Fq 'pager-done' "$GG_LOG"; then return 1; fi
        printf '%s' "$key"
        return 0
      fi
      sleep 0.05
    done
    return 1
  }
  for mode in real real-error; do
    export GG_MODE="$mode"
    : > "$GG_LOG"
    : > "$transcript"
    if [[ "$mode" == real ]]; then
      marker='GG README short fixture'; key=q
    else
      marker='Press Enter to return to fzf.'; key=$'\n'
    fi
    TERM=xterm-256color timeout 20s script -qefc 'stty rows 30 cols 100; "$GG_SCRIPT" second' "$transcript" < <(send_key "$marker" "$key")
    expected="$(printf 'api false\npages-complete\nfzf\nview owner/second\n')"
    if [[ "$mode" == real ]]; then expected+=$'\npager-done'; fi
    expected+=$'\nclone https://github.com/owner/second.git'
    [[ "$(cat "$GG_LOG")" == "$expected" ]]
    grep -aFq -- "$marker" "$transcript"
  done
  printf 'fzf 0.75.0 gg less pager and error recovery checks passed\n'
fi
printf 'gg checks passed\n'
