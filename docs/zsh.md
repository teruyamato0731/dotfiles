# zsh configuration

The zsh configuration is split into small files under
<code>.config/zsh</code>. mise links the directory to
<code>~/.config/zsh</code> and links the repository's
<code>.config/zsh/.zshenv</code> to <code>~/.zshenv</code>.

## Startup order

| File | Responsibility |
| --- | --- |
| <code>~/.zshenv</code> | Sets <code>ZDOTDIR</code> to the XDG zsh directory and disables Ubuntu's global compinit |
| <code>~/.config/zsh/.zprofile</code> | Adds <code>~/.local/bin</code> and activates mise for login shells |
| <code>~/.config/zsh/.zshrc</code> | Sources every matching file under <code>zshrc.d</code> in lexical order |

The split keeps the zsh environment source of truth in one place while
allowing interactive concerns to be changed independently.

## Interactive modules

| File | Configuration |
| --- | --- |
| <code>10-history.zsh</code> | Stores history under XDG state, shares history, ignores duplicate entries, and keeps 10,000 entries |
| <code>20-completion.zsh</code> | Loads mise-generated completions, compinit, case-flexible matching, and fzf-tab previews |
| <code>30-zle.zsh</code> | Sets emacs-style editing, history search arrows, word movement, and word deletion |
| <code>40-environment.zsh</code> | Adds <code>~/.local/bin</code> and activates mise |
| <code>50-integrations.zsh</code> | Loads fzf, fzf-tab, and the shared shell functions |
| <code>60-keybindings.zsh</code> | Adds the repository, worktree, Yazi, lazygit, and external editor widgets |
| <code>80-prompt.zsh</code> | Starts Starship when it is installed |
| <code>85-wezterm.zsh</code> | Reports project context to WezTerm on directory changes and at each prompt |
| <code>90-plugins.zsh</code> | Loads autosuggestions first and syntax highlighting last |

The plugin repositories and revisions are pinned in
<code>.config/mise/config.toml</code>; they are bootstrapped automatically.

## WezTerm project context

In interactive WezTerm sessions, the chpwd and precmd hooks compute the Git
worktree root name or current directory name only when PWD changes. They send
the cached Base64-encoded name as the OSC 1337 user variable
<code>dotfiles_tab_context</code> on directory changes and at each prompt,
provided standard output is a terminal. The terminal keeps this name while
foreground programs run. Directory changes inside ZLE widgets are reported
immediately when standard output is a terminal. The hooks do not change
Starship, the shell prompt, ZLE widgets, or OSC 7.

See [WezTerm tab titles](wezterm.md#project-based-tab-titles) for the
display and Docker fallback rules.

## Keybindings

| Key | Action |
| --- | --- |
| <code>Ctrl-O</code> | Run the <code>gcd</code> repository selector |
| <code>Ctrl-]</code> | Run <code>git wsw</code> |
| <code>Ctrl-X Ctrl-Y</code> | Launch Yazi and apply its final directory |
| <code>Ctrl-X Ctrl-G</code> | Launch lazygit and apply its final repository directory on successful exit |
| <code>Ctrl-X Ctrl-E</code> | Edit the command buffer in <code>VISUAL</code> or <code>EDITOR</code>; return without executing |
| <code>Ctrl-W</code> | Delete the previous word |
| <code>Alt-D</code> | Delete the next word |
| <code>Ctrl-Left</code> / <code>Ctrl-Right</code> | Move one word backward or forward |

After a ZLE widget returns, the prompt is reset so that output from the
interactive command does not corrupt the current prompt.

The standard <code>edit-command-line</code> widget supports multiline command
buffers. Save and exit the editor to return the edited text to the prompt,
then press Enter to execute it. The default editor remains <code>edit</code>.

## Completion and history

Completion files generated during bootstrap are stored under
<code>~/.local/share/zsh/site-functions</code>. The completion menu supports
case-flexible matching and separator-aware matching for names containing
dots, underscores, and hyphens.

fzf-tab previews files with bat, directories with eza, and exported variables
with their current values. Press <code>[</code> or <code>]</code> to switch
completion groups.

### mise completion previews

Use the normal Tab completion with mise. Tool names show the information from
`mise tool`; version candidates additionally show exact matches against
installed, active and requested versions using a fixed three-item checklist
at the bottom. Checked items indicate exact local matches; unchecked items
indicate no exact match, not a failed remote resolution. The metadata and
status line stay in the same positions while browsing versions. Prefixes
and aliases such as `latest` are not resolved by the preview.

When a registry shorthand has no local version information, the preview
also checks its resolved explicit backend (for example, `fzf` and
`aqua:junegunn/fzf`). If that identity has local versions, it displays them
with an `Explicit backend: <name>` notice below the status line (or metadata
for a tool name). The status then refers to that backend, not the shorthand:
mise can manage the two identifiers separately.

Try `mise ls-remote <Tab>`, `mise use -g <Tab>`,
`mise use fzf@<Tab>`, `mise <Tab>`, `mise tasks <Tab>` and
`mise run <Tab>`. Recognized commands show help and recognized task names
show their definitions, including top-level task completion. Command help
is discovered by comparing `mise help <command path>` with its parent's
help page: unknown names return the same page. This avoids a static list
of built-in commands or a generated metadata cache, and uses the native
help colors. Tool and explicit task argument contexts bypass the comparison.
Task previews use `mise tasks info`, never task execution with `--help`
(which some tasks forward to their run commands). Options, settings and
unknown contexts fall back to the completion description; actual file
candidates use bat or eza when available. The preview never replays the
typed command line.

Preview lookups use mise offline mode with automatic installs, self-updates
and upgrade pruning disabled, a short timeout when available, and no stdin.
Git network transports are disabled and experimental remote git task fetches
are disabled for task inspection. Missing cached information falls back to the
candidate description. The native completion itself is unchanged and can still
fetch version lists normally. Like native mise inspection, preview lookups may
read project configuration and mise's local cache.

To disable just these previews for the current shell:

```zsh
zstyle -d ':fzf-tab:complete:mise:*' fzf-preview
```

History is stored under <code>~/.local/state/zsh/history</code> by default.
If <code>XDG_STATE_HOME</code> is set, zsh uses that directory instead.

If the completion cache becomes stale, close the shell and remove the
generated file at <code>~/.cache/zsh/zcompdump</code> by default before
starting zsh again. If <code>XDG_CACHE_HOME</code> is set, the cache follows
that directory instead.
