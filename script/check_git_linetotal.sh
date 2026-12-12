#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
export PATH="$repo/bin:$PATH"
bash -n "$repo/bin/git-linetotal"
cd "$fixture"
if git linetotal; then exit 1; fi
git init -q -b main project
cd project
[[ "$(git linetotal)" == 0 ]]
printf 'one\ntwo\nlast' > single
git add -- single
[[ "$(git linetotal)" == 2 ]]
files=('space name' "quote'\"" '日本語' $'tab\tname' $'line\nend\n' '-')
for name in "${files[@]}"; do printf 'one\ntwo\nthree\n' > "$name"; done
git add -- "${files[@]}"
# Include a real gitlink index entry and a directory with local content.
git commit -qm initial
mkdir submodule sub
printf 'ignored\n' > submodule/file
git update-index --add --cacheinfo "160000,$(git rev-parse HEAD),submodule"
printf 'ignored\n' > deleted
git add -- deleted
rm -- deleted
ln -s single symlink
git add -- symlink
ln -s missing dangling
git add -- dangling
printf 'ignored\n' > untracked
printf 'changed\n' >> single
[[ "$(git linetotal)" == 21 ]]
(cd sub && [[ "$(git linetotal)" == 21 ]])
# Duplicate unmerged index stages are counted only once.
oid="$(git hash-object single)"
git hash-object -w single >/dev/null
git update-index --force-remove -- single
printf '100644 %s 1\tsingle\n100644 %s 2\tsingle\n100644 %s 3\tsingle\n' "$oid" "$oid" "$oid" | git update-index --index-info
[[ "$(git linetotal)" == 21 ]]
# A failing ls-files or wc must not be reported as a valid total.
mkdir "$fixture/bin"
export REAL_GIT="$(command -v git)" PATH="$fixture/bin:$PATH"
cat > "$fixture/bin/git" <<'GIT'
#!/usr/bin/env bash
if [[ "${1:-}" == ls-files ]]; then exit 7; fi
exec "$REAL_GIT" "$@"
GIT
chmod +x "$fixture/bin/git"
if output="$("$repo/bin/git-linetotal")"; then exit 1; fi
[[ -z "$output" ]]
rm -- "$fixture/bin/git"
cat > "$fixture/bin/wc" <<'WC'
#!/usr/bin/env bash
cat >/dev/null
printf '0\n'
exit 9
WC
chmod +x "$fixture/bin/wc"
if output="$(git linetotal)"; then exit 1; fi
[[ -z "$output" ]]
printf 'git linetotal checks passed\n'
