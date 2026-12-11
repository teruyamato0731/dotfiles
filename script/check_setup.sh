#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
setup_task="${repo}/.config/mise/tasks/setup"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT

# Isolate Git configuration and intercept every GitHub CLI call.
export GIT_CONFIG_GLOBAL="${fixture}/gitconfig"
export GH_LOG="${fixture}/gh.log"
export PATH="${fixture}/bin:${PATH}"
mkdir -p "${fixture}/bin"
cat > "${fixture}/bin/gh" <<'GH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$GH_LOG"
case "$*" in
  'auth status --hostname github.com --active') exit "$GH_STATUS" ;;
  'auth login --hostname github.com --git-protocol ssh --web') exit "$GH_LOGIN_STATUS" ;;
  *) exit 99 ;;
esac
GH
chmod +x "${fixture}/bin/gh"
export GH_STATUS=0 GH_LOGIN_STATUS=0

bash -n "$setup_task"
test -x "$setup_task"
"$setup_task"
test "$(git config --global --get-all include.path)" = '~/.config/git/dotfiles.gitconfig'
test "$(cat "$GH_LOG")" = 'auth status --hostname github.com --active'

# Preserve existing configuration and avoid duplicating the literal include.
rm -f -- "$GIT_CONFIG_GLOBAL"
git config --global --add include.path /other/gitconfig
git config --global user.name 'Existing Name'
git config --global user.email 'existing@example.com'
cp "$GIT_CONFIG_GLOBAL" "${fixture}/expected"
git config --file "${fixture}/expected" --add include.path '~/.config/git/dotfiles.gitconfig'
: > "$GH_LOG"
"$setup_task"
cmp "$GIT_CONFIG_GLOBAL" "${fixture}/expected"
test "$(cat "$GH_LOG")" = 'auth status --hostname github.com --active'

# Re-running with the include already present leaves the config unchanged.
: > "$GH_LOG"
"$setup_task"
cmp "$GIT_CONFIG_GLOBAL" "${fixture}/expected"
test "$(cat "$GH_LOG")" = 'auth status --hostname github.com --active'

# An unauthenticated account triggers login, and login failures propagate.
export GH_STATUS=1
: > "$GH_LOG"
"$setup_task"
test "$(cat "$GH_LOG")" = $'auth status --hostname github.com --active\nauth login --hostname github.com --git-protocol ssh --web'
cmp "$GIT_CONFIG_GLOBAL" "${fixture}/expected"
export GH_LOGIN_STATUS=7
status=0
"$setup_task" || status=$?
test "$status" -eq 7

# A malformed configuration must not be changed or trigger authentication.
printf '[broken\n' > "$GIT_CONFIG_GLOBAL"
cp "$GIT_CONFIG_GLOBAL" "${fixture}/expected"
: > "$GH_LOG"
if "$setup_task"; then
  exit 1
fi
cmp "$GIT_CONFIG_GLOBAL" "${fixture}/expected"
test ! -s "$GH_LOG"

printf 'Personal setup checks passed\n'
