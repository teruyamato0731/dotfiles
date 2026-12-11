#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
fixture="$(realpath -e -- "$fixture")"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_OPTIONAL_LOCKS=0
unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export WSW_CODE_LOG="$fixture/code.log"
export PATH="$fixture/bin:$PATH"
mkdir -p "$fixture/bin"

# Select a real remote-tracking branch from the generated candidates without
# opening fzf or fetching; record VS Code calls without launching the editor.
cat > "$fixture/bin/fzf" <<'FZF'
#!/usr/bin/env bash
set -euo pipefail
found=false
while read -r branch rest; do
  if [[ "$branch" == "$WSW_BRANCH" ]]; then
    found=true
  fi
done
$found || exit 1
printf '%s\n' "$WSW_BRANCH"
FZF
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
chmod +x "$fixture/bin/"{fzf,code,fd}

init_repo() {
  git init -q -b main "$1"
  git -C "$1" -c user.name=Test -c user.email=test@example.com commit -qm initial --allow-empty
}

add_candidate() {
  git -C "$source" update-ref "refs/remotes/origin/$1" HEAD
}

run_wsw() {
  (cd "$1" && WSW_BRANCH="$2" "$repo/bin/git-wsw")
}

expect_open() {
  local cwd="$1" branch="$2" target="$3" arg="${4:-.}"
  : > "$WSW_CODE_LOG"
  run_wsw "$cwd" "$branch"
  [[ "$(cat "$WSW_CODE_LOG")" == "$(printf '%s\n' "$target" "$arg")" ]]
  [[ "$(git -C "$target" symbolic-ref HEAD)" == "refs/heads/$branch" ]]
}

# Hash the complete fixture repository and worktree directories, including
# refs, worktree metadata, ordinary files and symlink entries (no dereference).
snapshot() {
  tar --sort=name -cf - -C "$parent" -- "${source##*/}" "${source##*/}.worktrees" | sha256sum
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
git -C "$source" remote add origin "$fixture/unused-origin"
add_candidate basic
expect_open "$source" basic "$source.worktrees/basic"

# Both the repository basename and its parent contain spaces and quotes.
parent="$fixture/parent with 'quotes'"
source="$parent/project \"quoted\""
mkdir -p "$parent"
init_repo "$source"
git -C "$source" remote add origin "$fixture/unused-origin"
for branch in feature/foo feature-foo 'fix/#123' fix/123 other plain file symlink dangling detached subdir; do
  add_candidate "$branch"
done
mkdir -p "$source/src/deep"
expect_open "$source/src/deep" feature/foo "$source.worktrees/feature-foo"
expect_open "$source.worktrees/feature-foo" 'fix/#123' "$source.worktrees/fix-123"
printf 'workspace\n' > "$source.worktrees/feature-foo/project.code-workspace"
expect_open "$source" feature/foo "$source.worktrees/feature-foo" ./project.code-workspace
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
# A directory inside a repository is not itself a worktree root.
# Make the generated target a real directory inside an enclosing Git repo.
# Here the worktree parent itself is a separate repository.
init_repo "$source.worktrees"
mkdir "$source.worktrees/subdir"
expect_reject subdir 'not the worktree root'

printf 'git-wsw checks passed\n'
