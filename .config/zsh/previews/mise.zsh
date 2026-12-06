# Invoked by fzf-tab in a separate zsh process, not in the interactive shell.
# Arguments: candidate, description, file path (if any), completion words.
emulate -L zsh

candidate=$1
description=$2
file_path=$3
shift 3
typeset -a input
input=("$@")

heading() {
  printf '\033[1;36m%s\033[0m\n\n' "$1"
}

fallback() {
  heading "$candidate"
  if [[ -n $description && $description != $candidate ]]; then
    print -r -- "$description"
  fi
  return 0
}

# Keep preview lookups non-interactive. In particular, do not let an ordinary
# mise information command trigger automatic installation, update or pruning.
preview_mise() {
  local -x MISE_OFFLINE=1 MISE_AUTO_INSTALL=0 MISE_SELF_UPDATE_AUTO=0
  local -x MISE_UPGRADE_AUTO_PRUNE=0 MISE_TASK_REMOTE_NO_CACHE=0
  local -x MISE_COLOR=0 GIT_ALLOW_PROTOCOL=file

  if [[ ${argv[-1]} == --help ]]; then
    MISE_COLOR=1
    local -x CLICOLOR_FORCE=1
  fi

  if (( $+commands[timeout] )); then
    command timeout -k 1s 2s mise "$@" </dev/null 2>/dev/null
  else
    command mise "$@" </dev/null 2>/dev/null
  fi
}

show_help() {
  local output
  output=$(preview_mise "$@" --help) || { fallback; return; }
  heading "mise $*"
  print -r -- "$output"
}

show_task() {
  local output
  # git:: remote tasks are experimental; don't fetch them just for a preview.
  local -x MISE_EXPERIMENTAL=0
  output=$(preview_mise tasks info -- "$candidate") || { fallback; return; }
  print -r -- "$output"
}

# A registry shorthand and an explicitly named backend can have separate
# installations/configuration entries. Only use the backend as a secondary
# lookup when the shorthand has no local version information.
has_local_versions() {
  local line values
  for line in "${(@f)1}"; do
    case $line in
      ('Installed Versions:'*|'Active Version:'*|'Requested Version:'*)
        values=${line#*:}
        values=${values#"${values%%[![:space:]]*}"}
        [[ -n $values && $values != '[none]' ]] && return 0
        ;;
    esac
  done
  return 1
}

show_tool() {
  local spec=$candidate tool version='' output line label values
  local backend='' backend_output
  local -a matches
  # fzf-tab may expose either a full tool@version or just the completion
  # fragment. The typed prefix identifies the tool in the latter case.
  if [[ $current == *@* && $spec != *@* ]]; then
    spec="${current%%@*}@$spec"
  fi
  tool=${spec%%@*}
  [[ -n $tool && $tool != -* ]] || { fallback; return; }
  [[ $spec == *@* ]] && version=${spec#*@}
  output=$(preview_mise tool -- "$tool") || { fallback; return; }
  # mise tool compares the requested tool identity strictly, even when a
  # registry name resolves to the same backend as an explicit config entry.
  if [[ $tool != *:* ]] && ! has_local_versions "$output"; then
    for line in "${(@f)output}"; do
      if [[ $line == 'Backend:'* ]]; then
        backend=${line#Backend:}
        backend=${backend#"${backend%%[![:space:]]*}"}
        break
      fi
    done
    if [[ $backend == *:* && $backend != -* && $backend != *[[:space:]]* ]] &&
       backend_output=$(preview_mise tool -- "$backend") &&
       has_local_versions "$backend_output"; then
      output=$backend_output
    else
      backend=''
    fi
  fi
  heading "$spec"
  # Keep metadata in a fixed position while browsing version candidates.
  print -r -- "$output"
  if [[ -n $version ]]; then
    # Mark exact local matches only. Aliases and prefixes are not resolved.
    for line in "${(@f)output}"; do
      case $line in
        ('Installed Versions:'*) label=Installed ;;
        ('Active Version:'*) label=Active ;;
        ('Requested Version:'*) label=Requested ;;
        (*) continue ;;
      esac
      values=${line#*:}
      if [[ " ${(j: :)${=values}} " == *" $version "* ]]; then
        matches+=("$label")
      fi
    done
    print
    local separator=''
    for label in Installed Active Requested; do
      printf '%s' "$separator"
      if (( ${matches[(Ie)$label]} )); then
        printf '\033[32m[✓]\033[0m %s' "$label"
      else
        printf '\033[2m[ ] %s\033[0m' "$label"
      fi
      separator='  '
    done
    print
    if [[ -n $backend ]]; then
      print -r -- "Explicit backend: $backend"
    fi
  elif [[ -n $backend ]]; then
    print
    print -r -- "Explicit backend: $backend"
  fi
}

main() {
  local current=${input[-1]-} command_name=${input[2]-}
  local -a before
  # Only the selected candidate is ever passed to a lookup. Never replay the
  # user's command line or interpret completion text as shell code.
  if [[ -n $file_path ]]; then
    if [[ -d $file_path ]] && (( $+commands[eza] )); then
      command eza --tree --level=2 --icons --color=always -- "$file_path" || fallback
    elif [[ -f $file_path && -r $file_path ]] && (( $+commands[bat] )); then
      command bat -n --color=always --paging=never -- "$file_path" || fallback
    else
      fallback
    fi
    return
  fi
  [[ -n $candidate && $candidate != -* && ${input[1]-} == mise ]] || { fallback; return; }
  before=("${input[@]}")
  before[-1]=()
  # The native preview API supplies words but not CURRENT. Only enrich
  # recognizable argument contexts; unknown contexts get the description.
  if (( $#before == 1 )); then
    case $candidate in
      (activate|backends|bootstrap|cache|completion|config|current|doctor|dotfiles|env|exec|fmt|generate|global|install|latest|link|local|lock|ls|ls-remote|outdated|plugins|prune|registry|run|search|settings|shell|tasks|tool|tool-alias|trust|uninstall|unuse|upgrade|use|vars|version|watch|where|which)
        show_help "$candidate" ;;
      (*) fallback ;;
    esac
    return
  fi
  if (( $#before == 2 )); then
    case "$command_name:$candidate" in
      (tasks:ls|tasks:info|tasks:deps|tasks:run|tasks:edit|tasks:add|tasks:rm|config:ls|config:get|config:set|settings:ls|settings:get|settings:set|settings:unset)
        show_help "$command_name" "$candidate"; return ;;
    esac
  fi
  if [[ $command_name == (run|r) && $#before == 2 ]] ||
     [[ $command_name == tasks && ${before[3]-} == info && $#before == 3 ]]; then
    show_task
    return
  fi
  case $command_name in
    (use|install|ls|ls-remote|tool|registry|uninstall|unuse|upgrade|latest|where|current)
      # Skip contexts with unrecognized flags (they might take a value).
      # Positional tool lists and common boolean flags need no special parser.
      local arg
      for arg in "${before[@]:2}"; do
        case $arg in
          (-g|--global|--local|--pin|--force|-f|--dry-run|-n|--installed|--current|--missing|--json|-J|--no-header|--)
            ;;
          (-*) fallback; return ;;
        esac
      done
      show_tool ;;
    (*) fallback ;;
  esac
}

main
