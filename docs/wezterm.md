# WezTerm and Docker integration

WezTerm is installed by the <code>host</code> profile. Use that profile on a
physical Ubuntu host:

~~~bash
~/dotfiles/install.sh host
~~~

The <code>dev</code> profile installs the shared CLI environment but does not
install the host-only WezTerm package or fonts. The configuration lives in
<code>.config/wezterm</code> and is linked to
<code>~/.config/wezterm</code>.

## Default terminal on Ubuntu

The `host` profile also links `~/.config/ubuntu-xdg-terminals.list` to
select WezTerm as the preferred terminal for `xdg-terminal-exec` (including
Ubuntu's default terminal shortcut). The `dev` profile does not manage this file.

If the file already exists and is not managed by mise, review its contents
and move it to a backup location before applying the host profile. To check
the selected terminal on an Ubuntu desktop, run:

```bash
xdg-terminal-exec --print-id
```

The expected desktop entry is `org.wezfurlong.wezterm.desktop`.

## Window defaults

- New windows start at 150 columns by 40 rows and are maximized at startup.
- The configured font is Moralerspace Neon HW at size 12 with a 1.1 line
  height.
- The color scheme is Humanoid dark (base16).
- Scrollback is 100,000 lines, the scroll bar is enabled, and audible bells
  are disabled.
- Kitty keyboard protocol support is enabled.

## Keybindings

| Key | Action |
| --- | --- |
| <code>Ctrl-Shift-D</code> | Select a running Docker container with a fuzzy selector |
| <code>Ctrl-Shift-T</code> | Open a new tab; container tabs stay in the same container |
| <code>Ctrl-Shift-G</code> | Open lazygit in the current container, or locally outside a container |
| <code>Ctrl-Shift-W</code> | Close the current pane without confirmation |
| <code>Alt-Enter</code> | Split the current pane using the configured horizontal action |
| <code>Alt-Shift-Enter</code> | Split the current pane using the configured vertical action |
| <code>Alt-H/J/K/L</code> | Move to the left, down, up, or right pane |
| <code>Ctrl-Shift-Arrow</code> | Resize the current pane |
| <code>Alt-1</code> ... <code>Alt-9</code> | Select a tab |
| <code>Ctrl-Backspace</code> | Delete the previous word |
| <code>Ctrl-Delete</code> | Delete the next word |

## Project-based tab titles

Tab titles follow the active pane and show a one-based tab number, matching
Alt-1 through Alt-9. For example:

- `1: ~`
- `2: dotfiles`
- `3: bite-cpp · nvim`
- `4: bachelor-thesis · codex`
- `5: mppi-navigation · Docker`

A manually set tab title overrides the automatic name and suffix. The tab
number remains visible. Otherwise, interactive zsh running in WezTerm
publishes the Git worktree root name (or current directory name outside Git)
on directory changes (including those inside ZLE widgets) and at each prompt,
when standard output is a terminal. The root directory is shown as `/` and
home as `~`. This name remains visible while applications run. Without shell context,
the formatter uses the current directory name, then the pane title.

On the host, the foreground executable name can add a suffix for nvim,
codex, edit, yazi, or lazygit; ordinary shell names are not appended.
Executable detection is best effort and does not inspect command arguments.

Docker panes instead append Docker. Their initial context is the Dev
Container workspace name, Compose project/service, or container name,
even without the dotfiles zsh configuration. Once zsh reports its context,
that takes precedence. Docker panes never use the host cwd as a fallback
and do not attempt to detect container processes.

Reload the WezTerm configuration and start a new zsh (or run `exec zsh`)
to enable this feature. Reconnect existing Docker panes to receive the
initial context. No OSC 7 or directory inheritance changes are introduced.

## Docker tabs and panes

<code>Ctrl-Shift-D</code> lists only running containers. For a Dev Container,
the selector displays its workspace name and uses Dev Container metadata to
determine the working directory and remote user. For a Compose service, it
displays the Compose project and service; for other containers, it displays
the container name and image. The working directory is used when opening the
shell but is not included in the selector label.

After selecting a container:

1. a new tab starts a login shell in the detected working directory;
2. the selected container identity is stored in the tab's pane;
3. new tabs and splits created from that pane execute in the same container;
4. <code>Ctrl-Shift-G</code> runs <code>exec lazygit</code> in that container.

The Docker command passes <code>TERM=xterm-256color</code>,
<code>COLORTERM=truecolor</code>, and <code>TERM_PROGRAM=WezTerm</code> so
terminal applications retain their color and keyboard behavior. If the
current pane is not associated with a Docker container, the tab and split
bindings use the normal local WezTerm domain.

For Dev Containers, the shell also detects an active VS Code Server session and
inherits <code>code</code>, <code>BROWSER</code>, and
<code>VSCODE_IPC_HOOK_CLI</code> when available. The same environment is passed
to lazygit; if no VS Code session is found, the container shell starts normally.

The host user must be able to run Docker commands. A stopped container is
removed from the selector; start it before using <code>Ctrl-Shift-D</code>.

## Neovim clipboard and terminals

Neovim's Space, y (with a motion or Visual selection) and Space, Y
explicitly copy to the system clipboard when its native provider is
available. Provider selection is left to Neovim, including in Docker
panes. Use Ctrl-Shift-V to paste from the desktop. No additional
clipboard configuration or WezTerm keybindings are required.

Space, t, t opens a project-root shell inside Neovim for quick commands.
Use WezTerm's existing panes and tabs for persistent shells, Yazi,
lazygit and other CLI workflows. See [Neovim](nvim.md).

## File hyperlinks

Click a recognized source path to open it in VS Code using the host `code`
CLI (with `--reuse-window --goto`). Examples: `src/main.py`,
`src/main.py:42:5`, `./main.cpp:10`, and `/absolute/path/main.cpp`.
Bare filenames are recognized when accompanied by a line number.
Paths are matched to their end; a dotted parent directory (such as
`github.com`) is not linked as a partial file path.
Standard web links retain their normal behavior.

Relative paths use the pane's current working directory at click time.
This feature resolves paths on the host; it does not map container or SSH
paths, and paths containing spaces are not supported by the custom rules.
The VS Code CLI must be available on the host.

## Configuration modules

| File | Responsibility |
| --- | --- |
| `wezterm.lua` | Configuration entry point, startup, terminal behavior |
| `appearance.lua` | Fonts, colors, window appearance, cursor |
| `tab_title.lua` | Active-pane project name, application or Docker suffix, and tab number |
| `keybindings.lua` | Key-to-action mapping |
| `hyperlinks.lua` | File hyperlink recognition and VS Code launching |
| `docker.lua` | Container discovery, metadata, selector, and pane actions |
| `docker_shell.lua` | Docker exec arguments and in-container shell initialization |

Docker integration uses ordinary local WezTerm panes running
`docker exec -it`, rather than defining a separate WezTerm domain for
each container. The shell writes an OSC 1337 user variable containing the
container ID, allowing subsequent keybindings to identify the container.
New tabs and splits re-inspect that ID and use the detected workspace or
configured working directory, not necessarily the current shell directory.

The shell initialization also looks for a live VS Code CLI IPC socket
and browser helper in readable process environments inside the container.
It restores those variables and adds the remote CLI directory to PATH
when available, then starts the first available login shell (zsh, bash,
or sh). This is a best-effort integration with VS Code Server internals,
not a stable Dev Container API. If the server is not running or its
environment cannot be read, the normal shell is still started.
