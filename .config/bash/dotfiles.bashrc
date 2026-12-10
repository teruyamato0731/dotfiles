# shellcheck shell=bash
# shellcheck disable=SC2034

if [[ -d "$HOME/.local/bin" ]] && [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
  PATH="$HOME/.local/bin:$PATH"
fi

if command -v mise >/dev/null 2>&1; then
  eval "$(mise activate bash)"
fi

# For PS1
GIT_PS1_SHOWDIRTYSTATE=true
GIT_PS1_SHOWUPSTREAM=auto
# shellcheck disable=SC2154
PS1='${debian_chroot:+($debian_chroot)}\[\033[01;32m\]\u\[\033[00m\] ➜ \[\033[01;34m\]\w\[\033[00m\]$(__git_ps1 " \[\033[0;36m\](\[\033[1;31m\]%s\[\033[0;36m\])\[\033[00m\]") \n\$ '

# For fzf
# shellcheck disable=SC1091
if [[ $- == *i* ]] && command -v fzf >/dev/null 2>&1; then
  source "${HOME}/dotfiles/.config/shell/fzf.sh"
  eval "$(fzf --bash)"
  _fzf_setup_completion path nano edit
fi

# Shared functions that need to change the current shell's working directory.
# Keep these separate so they can also be sourced from zsh in the future.
if [ -f "${HOME}/dotfiles/.config/shell/functions.sh" ]; then
  # shellcheck disable=SC1091
  source "${HOME}/dotfiles/.config/shell/functions.sh"
fi

if [[ $- == *i* ]]; then
  bind -x '"\C-o": "gcd"'
  bind -x '"\C-]": "git wsw"'
  bind -x '"\C-x\C-y": "y"'
  bind -x '"\C-x\C-g": "lg"'
fi
