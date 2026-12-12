#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
export GG_SCRIPT="$repo/bin/gg" GG_REAL_FZF="${1:-}"
export GG_LOG="$fixture/log" GG_PREVIEW="$fixture/preview"
export GG_MODE=select PATH="$fixture/bin:$PATH"
unset FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE
mkdir -p "$fixture/bin"

# Use real jq with the filter supplied by gg and simulate two API pages.
cat > "$fixture/bin/gh" <<'GH'
#!/usr/bin/env bash
set -euo pipefail
case "$1" in
  api)
    printf 'api\n' >> "$GG_LOG"
    [[ "$#" == 11 && "$2" == --paginate && "$3" == -X && "$4" == GET && "$5" == /user/repos && "$6" == -F && "$7" == sort=updated && "$8" == -F && "$9" == per_page=100 && "${10}" == --jq ]]
    filter="${11}"
    [[ "$GG_MODE" != empty ]] || exit 0
    jq -r "$filter" <<'PAGE1'
[{"full_name":"owner/first","clone_url":"https://github.com/owner/first.git","description":null,"language":null,"visibility":"private","default_branch":"main","updated_at":"2026-01-02T03:04:05Z","stargazers_count":0,"archived":false}]
PAGE1
    [[ "$GG_MODE" != api-error ]] || exit 7
    jq -r "$filter" <<'PAGE2'
[{"full_name":"owner/second","clone_url":"https://github.com/owner/second.git","description":"日本語\tline\n\"quote\" $(touch SHOULD_NOT_EXIST) \u001b[31m\u007f\u0085","language":"C++","visibility":"public","default_branch":"dev","updated_at":"2026-01-01T00:00:00Z","stargazers_count":42,"archived":true}]
PAGE2
    printf 'pages-complete\n' >> "$GG_LOG" ;;
  repo)
    [[ "$#" == 3 && "$2" == view && "$3" == owner/second ]]
    if [[ "$GG_MODE" == real ]]; then [[ -t 1 ]]; fi
    printf 'view %s\n' "$3" >> "$GG_LOG" ;;
  *) exit 99 ;;
esac
GH
cat > "$fixture/bin/ghq" <<'GHQ'
#!/usr/bin/env bash
set -euo pipefail
[[ "$#" == 2 && "$1" == get && "$2" == https://github.com/owner/second.git ]]
printf 'clone %s\n' "$2" >> "$GG_LOG"
[[ "$GG_MODE" != clone-error ]] || exit 9
GHQ
cat > "$fixture/bin/fzf" <<'FZF'
#!/usr/bin/env bash
set -euo pipefail
[[ "$(tail -n1 "$GG_LOG")" == pages-complete ]]
printf 'fzf\n' >> "$GG_LOG"
if [[ "$GG_MODE" == real ]]; then
  exec "$GG_REAL_FZF" "$@" --sync --no-height --no-preview --no-select-1 \
    --bind 'start:trigger(ctrl-r)+accept'
fi
mapfile -t rows
[[ "${#rows[@]}" == 2 ]]
preview= binding=
while (( $# )); do
  case "$1" in
    --preview) preview="$2"; shift ;;
    --bind) binding="$2"; shift ;;
  esac
  shift
done
case "$GG_MODE" in cancel) exit 130 ;; error) exit 2 ;; esac
for row in "${rows[@]}"; do
  IFS=$'\t' read -r name url payload <<< "$row"
  printf -v quoted '%q' "$payload"
  bash -c "${preview//\{3\}/$quoted}" >> "$GG_PREVIEW"
  bash -c "${preview//\{3\}/$quoted}" >/dev/null
done
[[ "$(cat "$GG_LOG")" == $'api\npages-complete\nfzf' ]]
[[ "$name" == owner/second ]]
command="${binding#ctrl-r:execute(}"
command="${command%)}"
printf -v quoted '%q' "$name"
bash -c "${command//\{1\}/$quoted}"
printf '%s\n' "$url"
FZF
chmod +x "$fixture/bin/"{gh,ghq,fzf}
cd "$fixture"
bash -n "$GG_SCRIPT"
: > "$GG_LOG"
"$GG_SCRIPT" second
[[ "$(cat "$GG_LOG")" == $'api\npages-complete\nfzf\nview owner/second\nclone https://github.com/owner/second.git' ]]
for expected in 'owner/first' 'Description: "(none)"' 'Language: (none)' 'Visibility: private' 'owner/second' '日本語\tline\n\"quote\"' '$(touch SHOULD_NOT_EXIST)' 'Visibility: public' 'Language: C++' 'Default branch: dev' 'Updated: 2026-01-01T00:00:00Z' 'Stars: 42' 'Archived: true'; do
  grep -F -- "$expected" "$GG_PREVIEW" >/dev/null
done
# No terminal control bytes from the API survive in the preview.
if LC_ALL=C grep -q $'\e\|\x7f' "$GG_PREVIEW"; then exit 1; fi
test ! -e SHOULD_NOT_EXIST

expect_exit() {
  local expected="$1" status=0
  : > "$GG_LOG"
  "$GG_SCRIPT" second || status=$?
  [[ "$status" == "$expected" ]]
}
GG_MODE=api-error expect_exit 7
[[ "$(cat "$GG_LOG")" == api ]]
GG_MODE=empty expect_exit 0
[[ "$(cat "$GG_LOG")" == api ]]
for mode in cancel error; do
  status=130
  [[ "$mode" != error ]] || status=2
  GG_MODE="$mode" expect_exit "$status"
  [[ "$(cat "$GG_LOG")" == $'api\npages-complete\nfzf' ]]
done
GG_MODE=clone-error expect_exit 9
[[ "$(tail -n1 "$GG_LOG")" == 'clone https://github.com/owner/second.git' ]]

if [[ -n "$GG_REAL_FZF" ]]; then
  [[ "$("$GG_REAL_FZF" --version)" == 0.75.0* ]]
  export GG_MODE=real
  : > "$GG_LOG"
  TERM=xterm-256color timeout 20s script -qec 'stty rows 30 cols 100; "$GG_SCRIPT" second' /dev/null </dev/null
  [[ "$(cat "$GG_LOG")" == $'api\npages-complete\nfzf\nview owner/second\nclone https://github.com/owner/second.git' ]]
  printf 'fzf 0.75.0 gg selection and README action check passed\n'
fi
printf 'gg checks passed\n'
