#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
export AMEND_SCRIPT="$repo/bin/git-amend"
export AMEND_REAL_FZF="${1:-}"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
export AMEND_REAL_GIT="$(command -v git)"
export PATH="$fixture/bin:$PATH"
export AMEND_LOG="$fixture/log" AMEND_MODE=unexpected
unset FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE
mkdir -p "$fixture/bin"

# Capture the original fzf bindings and exercise their commands with real Git.
cat > "$fixture/bin/fzf" <<'FZF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$AMEND_MODE" == real ]]; then
  exec "$AMEND_REAL_FZF" "$@" --sync --no-height --no-preview \
    --bind 'start:execute-silent(amend_change add {1})+accept'
fi
mapfile -t candidates
[[ "$AMEND_MODE" != unexpected ]]
declare -A bindings=()
preview=''
while (( $# )); do
  case "$1" in
    --bind) bindings[${2%%:*}]="${2#*:}"; shift ;;
    --preview) preview="$2"; shift ;;
    --select-1) exit 99 ;;
  esac
  shift
done

select_file() {
  local line decoded
  for line in "${candidates[@]}"; do
    token="${line%%$'\t'*}"
    decoded="$(printf '%s' "$token" | base64 -d; printf '.')"
    [[ "${decoded%.}" == "$1" ]] && return 0
  done
  return 1
}

invoke() {
  local command="$1" quoted
  printf -v quoted '%q' "$token"
  bash -c "${command//\{1\}/$quoted}"
}

act() {
  local binding="${bindings[$1]}"
  binding="${binding#execute(}"
  invoke "${binding%%)*}"
  if [[ "$1" != ctrl-o ]]; then
    local refreshed
    refreshed="$(amend_candidates)"
    mapfile -t candidates <<< "$refreshed"
  fi
}

token=''
case "$AMEND_MODE" in
  cancel) exit 130 ;;
  error) exit 2 ;;
  empty) exit 0 ;;
  stage-error)
    select_file "$AMEND_FILE"
    if invoke 'amend_action add {1}'; then exit 99; fi
    exit 130 ;;
  one|cancel-after-stage)
    [[ "${#candidates[@]}" == 1 ]]
    select_file "$AMEND_FILE"
    invoke "$preview" > "$AMEND_LOG.preview"
    act ctrl-o
    act tab
    [[ "$AMEND_MODE" == one ]] || exit 130 ;;
  all)
    # Inspect the individual candidates before staging, then exercise both
    # individual and all-file operations (including mixed staged/unstaged).
    [[ "${#candidates[@]}" == "$AMEND_COUNT" ]]
    [[ "${bindings[ctrl-r]}" == 'reload(amend_candidates)' ]]
    select_file tracked
    invoke "$preview" | grep -F '[Modified]' >/dev/null
    select_file deleted
    invoke "$preview" | grep -F '[Deleted]' >/dev/null
    while IFS= read -r -d '' name; do
      select_file "$name"
      invoke "$preview" > /dev/null
      act tab
    done < "$AMEND_LOG.names"
    select_file "$AMEND_FILE"
    invoke "$preview" > "$AMEND_LOG.preview"
    act shift-tab
    git --literal-pathspecs diff --cached --quiet HEAD -- "$AMEND_FILE"
    act ctrl-space
    if git --literal-pathspecs diff --cached --quiet HEAD -- "$AMEND_FILE"; then exit 99; fi
    act ctrl-space
    git --literal-pathspecs diff --cached --quiet HEAD -- "$AMEND_FILE"
    act ctrl-u
    git diff --cached --quiet HEAD --
    act ctrl-a ;;
  *) exit 99 ;;
esac
FZF
cat > "$fixture/bin/bat" <<'BAT'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$@"
while (( $# )); do
  if [[ "$1" == -- ]]; then shift; cat -- "$1"; exit; fi
  shift
done
cat
BAT
cat > "$fixture/bin/code" <<'CODE'
#!/usr/bin/env bash
printf '%s\0' "$@" > "$AMEND_LOG.code"
CODE
# Inject status failure without changing the real repository.
cat > "$fixture/bin/git" <<'GIT'
#!/usr/bin/env bash
if [[ "${AMEND_MODE:-}" == status-error && "${1:-}" == status ]]; then
  printf 'Simulated status error\n' >&2
  exit 7
fi
exec "$AMEND_REAL_GIT" "$@"
GIT
chmod +x "$fixture/bin/"{fzf,bat,code,git}

init_repo() {
  mkdir -p "$1"
  cd "$1"
  git init -q -b main
  printf 'original\n' > tracked
  git add -- tracked
  git commit -qm 'Original message'
}

expect_exit() {
  local expected="$1" status=0
  "$AMEND_SCRIPT" || status=$?
  [[ "$status" == "$expected" ]]
}

bash -n "$AMEND_SCRIPT"
init_repo "$fixture/clean"
head="$(git rev-parse HEAD)"
"$AMEND_SCRIPT"
[[ "$(git rev-parse HEAD)" == "$head" ]]
# Pre-staged shortcut bypasses fzf, passes commit arguments, preserves unstaged.
printf 'staged\n' >> tracked
git add -- tracked
printf 'unstaged\n' >> tracked
"$AMEND_SCRIPT" --author='Other <other@example.com>'
[[ "$(git log -1 --format=%s)" == 'Original message' ]]
[[ "$(git log -1 --format=%an)" == Other ]]
[[ "$(git show HEAD:tracked)" == $'original\nstaged' ]]
[[ "$(cat tracked)" == $'original\nstaged\nunstaged' ]]

init_repo "$fixture/single"
export AMEND_FILE=$'--日本 語\t\'"\n\n'
printf 'new\n' > "$AMEND_FILE"
head="$(git rev-parse HEAD)"
export AMEND_MODE=status-error
expect_exit 7
export AMEND_MODE=stage-error
touch .git/index.lock
expect_exit 130
rm -- .git/index.lock
export AMEND_MODE=cancel
expect_exit 130
[[ "$(git rev-parse HEAD)" == "$head" ]]
git diff --cached --quiet HEAD --
export AMEND_MODE=error
expect_exit 2
export AMEND_MODE=empty
expect_exit 1
export AMEND_MODE=cancel-after-stage
expect_exit 130
[[ "$(git rev-parse HEAD)" == "$head" ]]
[[ "$(git --literal-pathspecs show ":$AMEND_FILE")" == new ]]
cmp "$AMEND_LOG.code" <(printf './%s\0' "$AMEND_FILE")
grep -F '[New File]' "$AMEND_LOG.preview" >/dev/null
git restore --staged -- .
export AMEND_MODE=one
"$AMEND_SCRIPT"
[[ "$(git show "HEAD:$AMEND_FILE")" == new ]]
[[ "$(git log -1 --format=%s)" == 'Original message' ]]

init_repo "$fixture/multiple 'quotes'"
mkdir sub
printf 'delete\n' > deleted
printf 'rename\n' > old
git add -- deleted old
git commit -qm 'Changes message'
rm -- deleted
mv -- old renamed
printf 'modified\n' >> tracked
names=(tracked deleted old renamed 'space name' '日本語' "quote'\"" $'tab\tname' $'line\nend\n' '-option' ':(glob)*' 'a[1]' 'sub/file')
for name in "${names[@]:4}"; do printf 'new\n' > "$name"; done
printf '%s\0' "${names[@]}" > "$AMEND_LOG.names"
export AMEND_FILE=tracked AMEND_COUNT="${#names[@]}" AMEND_MODE=all
cd sub
"$AMEND_SCRIPT"
cd ..
[[ "$(git log -1 --format=%s)" == 'Changes message' ]]
[[ -z "$(git status --porcelain=v1)" ]]
[[ "$(git show HEAD:tracked)" == $'original\nmodified' ]]
for name in "${names[@]:3}"; do git cat-file -e "HEAD:$name"; done
if git cat-file -e HEAD:old 2>/dev/null || git cat-file -e HEAD:deleted 2>/dev/null; then exit 1; fi
grep -F '[Staged]' "$AMEND_LOG.preview" >/dev/null

# Corrupt the index only in a disposable repository. A diff failure must
# not be treated as staged changes or enter fzf.
init_repo "$fixture/bad-index"
export AMEND_MODE=unexpected
head="$(git rev-parse HEAD)"
printf 'invalid index\n' > .git/index
expect_exit 128
[[ "$(git rev-parse HEAD)" == "$head" ]]

mkdir "$fixture/unborn"
cd "$fixture/unborn"
git init -q -b main
export AMEND_MODE=unexpected
expect_exit 128
cd "$fixture"
expect_exit 128

# Exercise actual fzf field substitution in a pseudo-terminal when provided
# by CI. The single candidate contains tabs, quotes and trailing newlines.
if [[ -n "$AMEND_REAL_FZF" ]]; then
  [[ "$("$AMEND_REAL_FZF" --version)" == 0.75.0* ]]
  init_repo "$fixture/real-fzf"
  export AMEND_MODE=real AMEND_FILE=$'-real\t\'"\n\n'
  printf 'real fzf\n' > "$AMEND_FILE"
  TERM=xterm-256color timeout 20s script -qec 'stty rows 30 cols 100; "$AMEND_SCRIPT"' /dev/null </dev/null
  [[ "$(git show "HEAD:$AMEND_FILE")" == 'real fzf' ]]
  [[ "$(git log -1 --format=%s)" == 'Original message' ]]
  printf 'fzf 0.75.0 placeholder check passed\n'
fi

printf 'git-amend checks passed\n'
