# Ctrl+O: ghqリポジトリへ移動
_zle_gcd() {
  zle -I
  gcd
  local result=$?
  zle reset-prompt
  return "$result"
}

zle -N gcd-widget _zle_gcd
bindkey '^O' gcd-widget

# Ctrl+]: git wswを実行
_zle_git_wsw() {
  zle -I
  git wsw
  local result=$?
  zle reset-prompt
  return "$result"
}

zle -N git-wsw-widget _zle_git_wsw
bindkey '^]' git-wsw-widget

# Ctrl+X Ctrl+Y: yaziを開き、終了後にcwdを反映
_zle_yazi() {
  zle -I
  y </dev/tty
  local result=$?
  zle reset-prompt
  return "$result"
}

zle -N yazi-widget _zle_yazi
bindkey '^X^Y' yazi-widget

# Ctrl+X Ctrl+G: lazygitを開き、終了後にcwdを反映
_zle_lazygit() {
  zle -I
  lg </dev/tty
  local result=$?
  zle reset-prompt
  return "$result"
}

zle -N lazygit-widget _zle_lazygit
bindkey '^X^G' lazygit-widget

# Ctrl+X Ctrl+E: edit the command line without executing it.
autoload -Uz edit-command-line
zle -N edit-command-line
bindkey '^X^E' edit-command-line
