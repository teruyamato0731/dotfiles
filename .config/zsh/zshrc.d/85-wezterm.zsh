[[ -o interactive && $TERM_PROGRAM == WezTerm ]] || return 0

typeset -g _dotfiles_tab_pwd=''
typeset -g _dotfiles_tab_context=''

_dotfiles_wezterm_tab_context() {
  if [[ $_dotfiles_tab_pwd != "$PWD" ]]; then
    local root name
    root=$(command git rev-parse --show-toplevel 2>/dev/null) || root=$PWD
    if [[ $root == "$HOME" ]]; then
      name='~'
    elif [[ $root == / ]]; then
      name='/'
    else
      name=${root:t}
    fi

    _dotfiles_tab_context=$(printf '%s' "$name" | base64 -w0) || return 0
    _dotfiles_tab_pwd=$PWD
  fi

  # Re-send the cached value at each prompt, including after nested shells.
  printf '\033]1337;SetUserVar=dotfiles_tab_context=%s\007' "$_dotfiles_tab_context"
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _dotfiles_wezterm_tab_context
