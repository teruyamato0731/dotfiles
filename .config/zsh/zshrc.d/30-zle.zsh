# Base ZLE setup must run before fzf's key bindings are initialized.
bindkey -e
zmodload zsh/terminfo
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search

[[ -n ${terminfo[kcuu1]-} ]] &&
  bindkey "${terminfo[kcuu1]}" up-line-or-beginning-search

[[ -n ${terminfo[kcud1]-} ]] &&
  bindkey "${terminfo[kcud1]}" down-line-or-beginning-search

bindkey '^W' backward-kill-word
bindkey '^[d' kill-word

bindkey '^[[1;5D' backward-word
bindkey '^[[1;5C' forward-word

# Shift+Enter inserts a literal newline at the cursor, not accept-line.
_zle_insert_newline() {
  LBUFFER+=$'\n'
}
zle -N insert-newline _zle_insert_newline
bindkey '\e[13;2u' insert-newline
bindkey '\e[27;2;13~' insert-newline

# WezTerm's Kitty support is opt-in; legacy ZLE does not negotiate it.
# Request modifyOtherKeys level 1 only during ZLE input, keeping normal
# control-letter bindings intact. Restore legacy encoding before commands.
if [[ $TERM_PROGRAM == WezTerm ]]; then
  _zle_extended_keys_on() {
    printf '\e[>4;1m' >/dev/tty
  }
  _zle_extended_keys_off() {
    printf '\e[>4;0m' >/dev/tty
  }
  autoload -Uz add-zle-hook-widget
  add-zle-hook-widget zle-line-init _zle_extended_keys_on
  add-zle-hook-widget zle-line-finish _zle_extended_keys_off

  # modifyOtherKeys also changes the encoding of Shift+Tab.
  bindkey -s '\e[27;2;9~' '\e[Z'
fi
