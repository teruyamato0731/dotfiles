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
  'use --help'|'tasks info --help') printf '%s\n' 'Usage: mise ...' ;;
  'tasks info -- check') printf '%s\n' 'Task: check' 'Run: pytest' ;;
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
  [[ ${lines[3]} == 'Backend: aqua:junegunn/fzf' ]]
  [[ ${lines[4]} == 'Description: fuzzy finder' ]]
  [[ ${lines[5]} == 'Installed Versions: 0.74.5 0.74.4' ]]
  [[ ${lines[6]} == 'Active Version: 0.74.5' ]]
  [[ ${lines[7]} == 'Requested Version: 0.74' ]]
  [[ ${lines[9]} == *Installed*Active*Requested* ]]
  [[ ${lines[10]} == 'Explicit backend: aqua:junegunn/fzf' ]]
  [[ $#lines == 10 ]]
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
expect 'Usage: mise' use '' '' mise ''
expect 'Usage: mise' info '' '' mise tasks ''
expect 'Run: pytest' check '' '' mise run ''
expect 'Run: pytest' check '' '' mise tasks info ''
expect 'unknown description' missing 'unknown description' '' mise tool ''
: > "$PREVIEW_LOG"
expect 'global option' --global 'global option' '' mise use --
expect 'backend description' aqua 'backend description' '' mise registry --backend ''
expect 'setting description' color 'setting description' '' mise settings get ''
expect 'unrecognized command' arbitrary 'unrecognized command' '' mise ''
[[ ! -s $PREVIEW_LOG ]]

print -r -- 'mise preview tests passed'
