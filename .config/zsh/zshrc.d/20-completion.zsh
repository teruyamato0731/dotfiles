zsh_completion_dir="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/site-functions"
if [[ -d "$zsh_completion_dir" ]]; then
  typeset -U fpath
  fpath=("$zsh_completion_dir" "${fpath[@]}")
fi
unset zsh_completion_dir

mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
autoload -Uz compinit
compinit -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"

zstyle ':completion:*:*:git:*' user-commands \
  'amend:stage files interactively and amend the latest commit' \
  'wsw:select a remote branch and open it in a worktree' \
  'linetotal:count lines in tracked files'

# Completion settings
zstyle ':completion:*' menu no
zstyle ':completion:*' matcher-list \
  'm:{a-zA-Z}={A-Za-z}' \
  'r:|[._-]=** r:|=**'

if [[ -z ${LS_COLORS-} ]] && (( $+commands[dircolors] )); then
  eval "$(dircolors -b)"
fi

zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':completion:*' list-colors "${(s.:.)${LS_COLORS-}}"

zstyle ':fzf-tab:*' fzf-flags \
  --height=70% \
  --layout=reverse \
  --border

zstyle ':fzf-tab:complete:(cat|bat):*' fzf-preview \
  'bat -n --color=always "$realpath" 2>/dev/null || eza --tree --level=2 --icons --color=always "$realpath"'

zstyle ':fzf-tab:complete:cd:*' fzf-preview \
  'eza --tree --level=2 --icons --color=always "$realpath"'

zstyle ':fzf-tab:complete:(-parameter-|-brace-parameter-|export|unset):*' \
  fzf-preview 'print -r -- "${(P)word}"'

zstyle ':fzf-tab:complete:mise:*' fzf-preview \
  'command zsh -f "$ZDOTDIR/previews/mise.zsh" "$word" "${desc-}" "${realpath-}" "${words[@]}"'
zstyle ':fzf-tab:complete:mise:*' fzf-flags \
  --height=70% \
  --layout=reverse \
  --border \
  --preview-label-pos=2 \
  --color='preview-label:cyan:bold'
zstyle ':fzf-tab:complete:mise:*' fzf-bindings \
  'focus:transform-preview-label(setopt extendedglob; candidate={2}; printf " %s " "${candidate%%[[:blank:]]##--[[:blank:]]*}")'
# Preserve the order of native mise completion candidates.
zstyle ':completion:*:mise:*' sort false

zstyle ':fzf-tab:*' switch-group '[' ']'
