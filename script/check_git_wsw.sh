#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
fixture="$(realpath -e -- "$fixture")"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_OPTIONAL_LOCKS=0
unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
export WSW_REAL_GIT="$(command -v git)" WSW_REAL_FZF="${1:-}"
export WSW_CODE_LOG="$fixture/code.log" WSW_CANDIDATES="$fixture/candidates" WSW_PREVIEW="$fixture/preview"
export WSW_MODE=select
export PATH="$fixture/bin:$PATH"
unset FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE
mkdir -p "$fixture/bin"

# Fetch is real (local bare origin); select from its resulting candidates.
cat > "$fixture/bin/fzf" <<'FZF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$WSW_MODE" == real ]]; then
  exec "$WSW_REAL_FZF" "$@" --sync --no-height --no-preview --bind 'start:accept'
fi
cat > "$WSW_CANDIDATES"
case "$WSW_MODE" in cancel) exit 130 ;; error) exit 2 ;; select) ;; *) exit 99 ;; esac
preview=
while (( $# )); do
  case "$1" in --preview) preview="$2"; shift ;; esac
  shift
done
while IFS=$'\t' read -r ref branch rest; do
  if [[ "$branch" == "$WSW_BRANCH" ]]; then
    printf -v quoted '%q' "$ref"
    bash -c "${preview//\{1\}/$quoted}" > "$WSW_PREVIEW"
    printf '%s\n' "$branch"
    exit 0
  fi
done < "$WSW_CANDIDATES"
exit 1
FZF
cat > "$fixture/bin/git" <<'GIT'
#!/usr/bin/env bash
if [[ "${WSW_MODE:-}" == ref-error && "${1:-}" == for-each-ref ]]; then exit 7; fi
exec "$WSW_REAL_GIT" "$@"
GIT
cat > "$fixture/bin/code" <<'CODE'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$(pwd -P)" "$@" >> "$WSW_CODE_LOG"
CODE
# Only the unchanged workspace lookup is mocked; Git operations are real.
cat > "$fixture/bin/fd" <<'FD'
#!/usr/bin/env bash
set -euo pipefail
[[ "$*" == '-d 1 -e code-workspace .' ]] || exit 99
if [[ -f project.code-workspace ]]; then
  printf './project.code-workspace\n'
fi
FD
chmod +x "$fixture/bin/"{fzf,git,code,fd}

init_repo() {
  git init -q -b main "$1"
  git -C "$1" commit -qm initial --allow-empty
}

init_origin() {
  remote="$parent/origin.git"
  git init -q --bare -b main "$remote"
  git -C "$source" remote add origin "$remote"
  git -C "$source" push -q origin main
}

add_candidate() {
  git --git-dir="$remote" update-ref "refs/heads/$1" "$(git -C "$source" rev-parse HEAD)"
}

run_wsw() {
  (cd "$1" && WSW_BRANCH="$2" "$repo/bin/git-wsw" "$2")
}

expect_open() {
  local cwd="$1" branch="$2" target="$3" arg="${4:-.}"
  : > "$WSW_CODE_LOG"
  run_wsw "$cwd" "$branch"
  [[ "$(cat "$WSW_CODE_LOG")" == "$(printf '%s\n' "$target" "$arg")" ]]
  [[ "$(git -C "$target" symbolic-ref HEAD)" == "refs/heads/$branch" ]]
}

# Exclude FETCH_HEAD, which a successful fetch rewrites. Remote refs are
# already synchronized; compare content and modes, ignoring fetch timestamps.
snapshot() {
  tar --sort=name --mtime=@0 --exclude="${source##*/}/.git/FETCH_HEAD" -cf - -C "$parent" -- "${source##*/}" "${source##*/}.worktrees" | sha256sum
}

expect_reject() {
  local branch="$1" reason="$2" before
  before="$(snapshot)"
  : > "$WSW_CODE_LOG"
  if run_wsw "$source" "$branch" > "$fixture/stdout" 2> "$fixture/stderr"; then
    printf 'Unexpected success for %s\n' "$branch" >&2
    exit 1
  fi
  grep -F -- "$reason" "$fixture/stderr"
  test ! -s "$WSW_CODE_LOG"
  [[ "$(snapshot)" == "$before" ]]
}

bash -n "$repo/bin/git-wsw"
parent="$fixture/normal"
source="$parent/project"
mkdir -p "$parent"
init_repo "$source"
init_origin
add_candidate basic
expect_open "$source" basic "$source.worktrees/basic"
[[ "$(git -C "$source" for-each-ref --format='%(upstream)' refs/heads/basic)" == refs/remotes/origin/basic ]]

# Both the repository basename and its parent contain spaces and quotes.
parent="$fixture/parent with 'quotes'"
source="$parent/project \"quoted\""
mkdir -p "$parent"
init_repo "$source"
init_origin
for branch in feature/foo feature-foo 'fix/#123' fix/123 other plain file symlink dangling detached subdir feature/origin/foo feature/HEAD-test archive-test wip-test local-preferred; do
  add_candidate "$branch"
done
git -C "$source" branch local-preferred
local_oid="$(git -C "$source" rev-parse HEAD)"
git -C "$source" commit -qm 'HEAD archive wip in subject' --allow-empty
remote_oid="$(git -C "$source" rev-parse HEAD)"
git -C "$source" push -q origin HEAD:refs/heads/local-preferred HEAD:refs/heads/feature/HEAD-test
# Same-name tag points to a different commit from the local branch.
git -C "$source" tag local-preferred "$remote_oid"
git -C "$source" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
git -C "$source" update-ref refs/remotes/other/foreign "$remote_oid"
mkdir -p "$source/src/deep"
expect_open "$source/src/deep" feature/foo "$source.worktrees/feature-foo"
expect_open "$source.worktrees/feature-foo" 'fix/#123' "$source.worktrees/fix-123"
printf 'workspace\n' > "$source.worktrees/feature-foo/project.code-workspace"
expect_open "$source" feature/foo "$source.worktrees/feature-foo" ./project.code-workspace
expect_open "$source" local-preferred "$source.worktrees/local-preferred"
[[ "$(git -C "$source.worktrees/local-preferred" rev-parse HEAD)" == "$local_oid" ]]
grep -F 'HEAD archive wip in subject' "$WSW_PREVIEW"
git -C "$source" switch -q --detach HEAD
expect_open "$source" feature/HEAD-test "$source.worktrees/feature-HEAD-test"
[[ "$(git -C "$source.worktrees/feature-HEAD-test" rev-parse HEAD)" == "$remote_oid" ]]
expect_open "$source" feature/origin/foo "$source.worktrees/feature-origin-foo"
[[ "$(git -C "$source" for-each-ref --format='%(upstream)' refs/heads/feature/origin/foo)" == refs/remotes/origin/feature/origin/foo ]]
cut -f2 "$WSW_CANDIDATES" > "$fixture/branches"
for branch in HEAD archive-test wip-test foreign; do
  if grep -Fx -- "$branch" "$fixture/branches"; then exit 1; fi
done
for branch in feature/origin/foo feature/HEAD-test; do grep -Fx -- "$branch" "$fixture/branches"; done
grep -F 'HEAD archive wip in subject' "$WSW_CANDIDATES"

# No selection or a failing fetch/ref read must not open or create a worktree.
for mode in cancel error ref-error; do
  export WSW_MODE="$mode"
  : > "$WSW_CODE_LOG"
  before="$(snapshot)"
  status=0
  run_wsw "$source" plain || status=$?
  case "$mode" in cancel) [[ "$status" == 130 ]] ;; error) [[ "$status" == 2 ]] ;; ref-error) [[ "$status" == 7 ]] ;; esac
  test ! -s "$WSW_CODE_LOG"
  [[ "$(snapshot)" == "$before" ]]
done
export WSW_MODE=select
git -C "$source" remote set-url origin "$fixture/missing-origin"
: > "$WSW_CODE_LOG"
: > "$WSW_CANDIDATES"
if run_wsw "$source" plain; then exit 1; fi
test ! -s "$WSW_CODE_LOG"
test ! -s "$WSW_CANDIDATES"
test ! -e "$source.worktrees/plain"
git -C "$source" remote set-url origin "$remote"

expect_reject feature-foo 'expected refs/heads/feature-foo'
expect_reject fix/123 'expected refs/heads/fix/123'
init_repo "$source.worktrees/other"
expect_reject other 'different repository'
mkdir "$source.worktrees/plain"
printf 'keep\n' > "$source.worktrees/plain/sentinel"
expect_reject plain 'not a Git worktree'
printf 'keep\n' > "$source.worktrees/file"
expect_reject file 'not a directory'
ln -s "$source.worktrees/feature-foo" "$source.worktrees/symlink"
expect_reject symlink 'symbolic link'
ln -s "$fixture/missing" "$source.worktrees/dangling"
expect_reject dangling 'symbolic link'
git -C "$source" worktree add -q --detach "$source.worktrees/detached" HEAD
expect_reject detached 'HEAD is not symbolic'
# The generated target is a subdirectory inside an enclosing Git repo.
init_repo "$source.worktrees"
mkdir "$source.worktrees/subdir"
expect_reject subdir 'not the worktree root'

if [[ -n "$WSW_REAL_FZF" ]]; then
  [[ "$("$WSW_REAL_FZF" --version)" == 0.75.0* ]]
  add_candidate actual-fzf-unique
  export WSW_MODE=real WSW_SCRIPT="$repo/bin/git-wsw" WSW_SOURCE="$source"
  : > "$WSW_CODE_LOG"
  TERM=xterm-256color timeout 20s script -qec 'stty rows 30 cols 100; cd "$WSW_SOURCE"; "$WSW_SCRIPT" actual-fzf-unique' /dev/null </dev/null
  [[ "$(git -C "$source.worktrees/actual-fzf-unique" symbolic-ref HEAD)" == refs/heads/actual-fzf-unique ]]
  [[ "$(cat "$WSW_CODE_LOG")" == "$(printf '%s\n' "$source.worktrees/actual-fzf-unique" .)" ]]
  printf 'fzf 0.75.0 git-wsw selection check passed\n'
fi
printf 'git-wsw checks passed\n'
