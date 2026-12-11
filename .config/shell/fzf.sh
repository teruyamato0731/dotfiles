# shellcheck shell=bash

# Use fd (https://github.com/sharkdp/fd) for listing path candidates.
# - The first argument to the function ($1) is the base path to start traversal
# - See the source code (completion.{bash,zsh}) for the details.
_fzf_compgen_path() {
  local completion_command
  local -a type_opts=()

  if [ -n "${ZSH_VERSION-}" ]; then
    # fzf's zsh completion exposes cmd_word through dynamic scope.
    completion_command="${cmd_word-}"
  else
    completion_command="${COMP_WORDS[0]-}"
  fi

  case "$completion_command" in
    cat|bat) type_opts=(--type f) ;;
  esac

  if [ "$1" = "." ]; then
    fd "${type_opts[@]}" --hidden --exclude '.git' .
  else
    fd "${type_opts[@]}" --hidden --exclude '.git' . "$1"
  fi
}

# Use fd to generate the list for directory completion
_fzf_compgen_dir() {
  if [ "$1" = "." ]; then
    fd --type d --hidden --exclude '.git' .
  else
    fd --type d --hidden --exclude '.git' . "$1"
  fi
}

_fzf_comprun() {
  local command="$1"
  shift

  case "$command" in
    (export|unset)
      fzf --preview "eval 'echo \$'{}" "$@"
      ;;
    (ssh)
      fzf --preview 'ssh -G -- {} 2>/dev/null | bat --color=always --style=plain --language=ssh_config' \
          --preview-label=' effective ssh config ' \
          "$@"
      ;;
    (*)
      eval "fzf ${FZF_CTRL_T_OPTS}" '"$@"'
      ;;
  esac
}
