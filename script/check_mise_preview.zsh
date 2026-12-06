# Test the preview renderer with a fake mise; no network or tool installation.
emulate -L zsh
set -eu
root=${0:A:h:h}
renderer="$root/.config/zsh/previews/mise.zsh"
zsh -n "$renderer"
zsh -n "$root/.config/zsh/zshrc.d/20-completion.zsh"

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export PATH="$tmp:$PATH"
export PREVIEW_LOG="$tmp/calls"

cat > "$tmp/mise" <<'MOCK'
#!/bin/sh
set -eu
test "$MISE_OFFLINE" = 1
test "$MISE_AUTO_INSTALL" = 0
test "$MISE_SELF_UPDATE_AUTO" = 0
test "$MISE_UPGRADE_AUTO_PRUNE" = 0
test "$GIT_ALLOW_PROTOCOL" = file
printf '%s\n' "$*" >> "$PREVIEW_LOG"
case "$*" in
  'tool -- aqua:junegunn/fzf')
    printf '%s\n' 'Backend: aqua:junegunn/fzf' 'Description: fuzzy finder' \
      'Installed Versions: 0.74.5 0.74.4' 'Active Version: 0.74.5' \
      'Requested Version: 0.74'
    ;;
  'tool -- fd')
    printf '%s\n' 'Backend: aqua:sharkdp/fd' 'Installed Versions: 10.5.1' \
      'Active Version: 10.5.1' 'Requested Version: 10'
    ;;
  'tool -- fzf')
    printf '%s\n' 'Backend:            aqua:junegunn/fzf' \
      'Description:        fuzzy finder' 'Installed Versions:' 'Tool Options:       [none]'
    ;;
  'tool -- missing-backend')
    printf '%s\n' 'Backend: aqua:example/missing' 'Installed Versions:'
    ;;
  'help'|'help arbitrary'|'help check')
    test "$MISE_COLOR" = 1
    test "$CLICOLOR_FORCE" = 1
    printf '%s\n' 'Usage: mise <COMMAND>' ;;
  'help use'|'help u') printf '\033[1mUsage:\033[0m mise use [TOOL]\n' ;;
  'help tasks'|'help tasks unknown') printf '%s\n' 'Usage: mise tasks <COMMAND>' ;;
  'help tasks info'|'help tasks info unknown') printf '%s\n' 'Usage: mise tasks info <TASK>' ;;
  'help settings get'|'help settings get color') printf '%s\n' 'Usage: mise settings get <KEY>' ;;
  'help bootstrap'|'help bootstrap unknown') printf '%s\n' 'Usage: mise bootstrap <COMMAND>' ;;
  'help bootstrap packages') printf '%s\n' 'Usage: mise bootstrap packages <COMMAND>' ;;
  'help bootstrap packages where') printf '%s\n' 'Usage: mise bootstrap packages where <PACKAGE>' ;;
  'tasks info -- check'|'tasks info -- nvim:sync') printf '%s\n' 'Task: check' 'Run: pytest' ;;
  *) exit 1 ;;
esac
MOCK
chmod +x "$tmp/mise"

expect() {
  local needle=$1
  shift
  local output
  output=$(zsh -f "$renderer" "$@")
  if [[ $output != *"$needle"* ]]; then
    print -u2 -r -- "Expected: $needle"
    print -u2 -r -- "Actual: $output"
    return 1
  fi
}

# Verify the exact status line (including ANSI styles), not the metadata.
expect_status() {
  local installed=$1 active=$2 requested=$3
  shift 3
  local output label expected='' separator='' flag
  local -a labels=(Installed Active Requested)
  local -a flags=("$installed" "$active" "$requested")
  local i
  for i in 1 2 3; do
    label=${labels[i]}
    flag=${flags[i]}
    expected+="$separator"
    if [[ $flag == 1 ]]; then
      expected+=$'\033[32m[✓]\033[0m '"$label"
    else
      expected+=$'\033[2m[ ] '"$label"$'\033[0m'
    fi
    separator='  '
  done
  expect "$expected" "$@"
}

expect 'Explicit backend: aqua:junegunn/fzf' fzf '' '' mise ls-remote ''
expect_status 1 1 0 10.5.1 '' '' mise use fd@
output=$(zsh -f "$renderer" 10.5.1 '' '' mise use fd@)
[[ $output != *'Explicit backend:'* ]]
output=$(zsh -f "$renderer" 0.74.5 '' '' mise use aqua:junegunn/fzf@)
[[ $output != *'Explicit backend:'* ]]

# Metadata and footer must keep their positions across version candidates.
typeset -a lines
for version in 0.74.5 0.74.4 0.73.0 latest; do
  output=$(zsh -f "$renderer" "$version" '' '' mise use fzf@)
  lines=("${(@f)output}")
  [[ ${lines[1]} == 'Backend: aqua:junegunn/fzf' ]]
  [[ ${lines[2]} == 'Description: fuzzy finder' ]]
  [[ ${lines[3]} == 'Installed Versions: 0.74.5 0.74.4' ]]
  [[ ${lines[4]} == 'Active Version: 0.74.5' ]]
  [[ ${lines[5]} == 'Requested Version: 0.74' ]]
  [[ ${lines[7]} == *Installed*Active*Requested* ]]
  [[ ${lines[8]} == 'Explicit backend: aqua:junegunn/fzf' ]]
  [[ $#lines == 8 ]]
done
expect 'Backend: aqua:example/missing' missing-backend '' '' mise tool ''
output=$(zsh -f "$renderer" missing-backend '' '' mise tool '')
[[ $output != *'Explicit backend:'* ]]
expect 'Backend: aqua:junegunn/fzf' fzf '' '' mise use -g fz
expect_status 1 1 0 0.74.5 '' '' mise use -g fzf@
expect_status 1 0 0 fzf@0.74.4 '' '' mise use fzf@
expect_status 0 0 1 0.74 '' '' mise use fzf@
for version in latest 0.73.0 0.7; do
  expect_status 0 0 0 "$version" '' '' mise use fzf@
done
expect_status 1 1 0 0.74.5 '' '' mise use node aqua:junegunn/fzf@
# Built-in names, aliases and arbitrarily nested paths are discovered using
# the explicit help route. Preserve ANSI from the native help renderer.
expect $'\033[1mUsage:\033[0m mise use' use '' '' mise ''
expect $'\033[1mUsage:\033[0m mise use' u '' '' mise ''
expect 'Usage: mise tasks info' info '' '' mise tasks ''
expect 'Usage: mise bootstrap packages' packages '' '' mise bootstrap ''
expect 'Usage: mise bootstrap packages where' where '' '' mise bootstrap packages ''
expect 'Run: pytest' check '' '' mise ''
expect 'Run: pytest' nvim:sync '' '' mise ''
expect 'Run: pytest' check '' '' mise run ''
expect 'Run: pytest' check '' '' mise tasks info ''
expect 'Run: pytest' check '' '' mise tasks run ''
expect 'unknown description' missing 'unknown description' '' mise tool ''

# Parent help must not be displayed for unknown candidates or argument values.
output=$(zsh -f "$renderer" unknown 'unknown subcommand' '' mise tasks '')
[[ $output == 'unknown subcommand' ]]
output=$(zsh -f "$renderer" color 'setting description' '' mise settings get '')
[[ $output == 'setting description' ]]
: > "$PREVIEW_LOG"
output=$(zsh -f "$renderer" arbitrary 'unrecognized command' '' mise '')
[[ $output == 'unrecognized command' ]]
[[ $(<"$PREVIEW_LOG") == $'help arbitrary\nhelp\ntasks info -- arbitrary' ]]
: > "$PREVIEW_LOG"
expect 'global option' --global 'global option' '' mise use --
expect 'backend description' aqua 'backend description' '' mise registry --backend ''
expect 'flag value' value 'flag value' '' mise config --file ''
[[ ! -s $PREVIEW_LOG ]]

# Frequent tool/version lookups must not invoke the help comparison.
: > "$PREVIEW_LOG"
expect_status 1 1 0 10.5.1 '' '' mise use fd@
[[ $(<"$PREVIEW_LOG") == 'tool -- fd' ]]

print -r -- 'mise preview tests passed'
