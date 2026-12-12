#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
export GSW_REAL_GIT="$(command -v git)" GSW_REAL_FZF="${1:-}"
export GSW_LOG="$fixture/candidates" GSW_PREVIEW_LOG="$fixture/preview"
export PATH="$fixture/bin:$PATH"
unset FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE
mkdir -p "$fixture/bin"

cat > "$fixture/bin/fzf" <<'FZF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$GSW_MODE" == real* ]]; then
  if [[ "$GSW_MODE" == real-create ]]; then
    exec "$GSW_REAL_FZF" "$@" --sync --no-height --no-preview --bind 'start:trigger(ctrl-q)'
  fi
  exec "$GSW_REAL_FZF" "$@" --sync --no-height --no-preview --bind 'start:accept'
fi
cat > "$GSW_LOG"
preview= create= query=
while (( $# )); do
  case "$1" in
    --preview) preview="$2"; shift ;;
    --bind) [[ "$2" != ctrl-q:become\(* ]] || create="${2#ctrl-q:become(}"; shift ;;
    --query) query="$2"; shift ;;
  esac
  shift
done
case "$GSW_MODE" in
  cancel) exit 130 ;;
  error) exit 2 ;;
  create)
    printf -v quoted '%q' "$query"
    command="${create%)}"
    exec bash -c "${command//\{q\}/$quoted}" ;;
  select)
    while IFS=$'\t' read -r branch ref || [[ -n "$branch" ]]; do
      if [[ "$branch" == "$query" ]]; then
        printf -v quoted '%q' "$ref"
        bash -c "${preview//\{2\}/$quoted}" > "$GSW_PREVIEW_LOG"
        printf '%s\n' "$ref"
        exit 0
      fi
    done < "$GSW_LOG"
    exit 1 ;;
  *) exit 99 ;;
esac
FZF
cat > "$fixture/bin/git" <<'GIT'
#!/usr/bin/env bash
if [[ "${GSW_MODE:-}" == ref-error && "${1:-}" == for-each-ref ]]; then exit 7; fi
# Make successful creation write to stdout to test become's output isolation.
if [[ "${GSW_MODE:-}" == create && "${1:-}" == switch && "${2:-}" == -c ]]; then
  "$GSW_REAL_GIT" "$@" || exit "$?"
  printf 'not a selection\n'
  exit 0
fi
exec "$GSW_REAL_GIT" "$@"
GIT
chmod +x "$fixture/bin/"{fzf,git}

bash -n "$repo/bin/gsw"
cd "$fixture"
git init -q -b main project
cd project
git commit -qm local --allow-empty
local_oid="$(git rev-parse HEAD)"
git branch both
git branch local-only
git branch feature/origin/local
git commit -qm remote --allow-empty
remote_oid="$(git rev-parse HEAD)"
git remote add origin "$fixture/unused-origin"
git remote add other "$fixture/unused-other"
for branch in both remote-only feature/origin/foo feature/HEAD-test archive-test wip-test; do
  git update-ref "refs/remotes/origin/$branch" "$remote_oid"
done
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/both
git update-ref refs/remotes/other/other-only "$remote_oid"
git tag both "$remote_oid"
git switch -q --detach HEAD
export GSW_MODE=select
"$repo/bin/gsw" both
[[ "$(git symbolic-ref HEAD)" == refs/heads/both ]]
[[ "$(git rev-parse HEAD)" == "$local_oid" ]]
grep -F local "$GSW_PREVIEW_LOG"
# Exact expected sorted candidates; origin/both must not appear.
printf '%s\t%s\n' archive-test refs/remotes/origin/archive-test both refs/heads/both \
  feature/HEAD-test refs/remotes/origin/feature/HEAD-test feature/origin/foo refs/remotes/origin/feature/origin/foo \
  feature/origin/local refs/heads/feature/origin/local local-only refs/heads/local-only main refs/heads/main \
  remote-only refs/remotes/origin/remote-only wip-test refs/remotes/origin/wip-test > "$fixture/expected"
# Candidate stream may omit the final newline.
[[ "$(cat "$GSW_LOG")" == "$(cat "$fixture/expected")" ]]
"$repo/bin/gsw" local-only
[[ "$(git symbolic-ref HEAD)" == refs/heads/local-only ]]
"$repo/bin/gsw" feature/origin/foo
[[ "$(git symbolic-ref HEAD)" == refs/heads/feature/origin/foo ]]
[[ "$(git rev-parse HEAD)" == "$remote_oid" ]]
[[ "$(git for-each-ref --format='%(upstream)' refs/heads/feature/origin/foo)" == refs/remotes/origin/feature/origin/foo ]]
"$repo/bin/gsw" remote-only
[[ "$(git for-each-ref --format='%(upstream)' refs/heads/remote-only)" == refs/remotes/origin/remote-only ]]

expect_failure() {
  local status=0 before
  before="$(git symbolic-ref HEAD)"
  "$repo/bin/gsw" "$1" || status=$?
  [[ "$status" == "$2" ]]
  [[ "$(git symbolic-ref HEAD)" == "$before" ]]
}
export GSW_MODE=cancel
expect_failure main 130
export GSW_MODE=error
expect_failure main 2
export GSW_MODE=ref-error
expect_failure main 7
export GSW_MODE=create
"$repo/bin/gsw" new-branch
[[ "$(git symbolic-ref HEAD)" == refs/heads/new-branch ]]
expect_failure new-branch 128

if [[ -n "$GSW_REAL_FZF" ]]; then
  [[ "$("$GSW_REAL_FZF" --version)" == 0.75.0* ]]
  export GSW_MODE=real-select GSW_SCRIPT="$repo/bin/gsw"
  TERM=xterm-256color timeout 20s script -qec 'stty rows 30 cols 100; "$GSW_SCRIPT" local-only' /dev/null </dev/null
  [[ "$(git symbolic-ref HEAD)" == refs/heads/local-only ]]
  export GSW_MODE=real-create
  TERM=xterm-256color timeout 20s script -qec 'stty rows 30 cols 100; "$GSW_SCRIPT" actual-new' /dev/null </dev/null
  [[ "$(git symbolic-ref HEAD)" == refs/heads/actual-new ]]
  status=0
  TERM=xterm-256color timeout 20s script -qec 'stty rows 30 cols 100; "$GSW_SCRIPT" invalid..branch' /dev/null </dev/null || status=$?
  [[ "$status" == 128 ]]
  [[ "$(git symbolic-ref HEAD)" == refs/heads/actual-new ]]
  printf 'fzf 0.75.0 gsw selection and become checks passed\n'
fi
printf 'gsw checks passed\n'
