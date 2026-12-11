# lazygit

Start lazygit with either command:

~~~bash
lazygit
lg
~~~

The <code>lg</code> shell function is available in Bash and zsh and passes
arguments through to lazygit. Unlike the standalone <code>lazygit</code>
command, it can update the current shell's working directory on exit.
The standard in-app help remains available with <code>?</code>.

## Directory switching and shortcuts

Run <code>lg</code> or press <code>Ctrl-X Ctrl-G</code> at an interactive Bash
or zsh prompt. After switching repositories or worktrees in lazygit, quit
with <code>q</code> to follow the final repository directory in the shell.
Use <code>Shift-Q</code> or <code>Ctrl-Q</code> to quit without changing the
shell directory. This matches the exit shortcuts in [Yazi](yazi.md).

The wrapper uses lazygit's
[LAZYGIT_NEW_DIR_FILE](https://github.com/jesseduffield/lazygit/blob/v0.66.3/README.md#changing-directory-on-exit)
mechanism with a unique temporary file per invocation. It removes the file
on normal return, changes directory only on successful exit when a valid
new directory is reported, and preserves lazygit's exit status unless the
directory change fails.

WezTerm's <code>Ctrl-Shift-G</code> shortcut is separate: it starts lazygit
in a new tab and does not change the original shell's directory. See
[WezTerm and Docker integration](wezterm.md).

## UI settings

The configuration in <code>.config/lazygit/config.yml</code>:

| Setting | Effect |
| --- | --- |
| <code>language: ja</code> | Uses Japanese UI text |
| <code>nerdFontsVersion: 3</code> | Uses Nerd Font v3 glyph mappings |
| <code>showNumstatInFilesView: true</code> | Shows added and removed line counts in the files view |
| <code>showDivergenceFromBaseBranch: arrowAndNumber</code> | Shows both direction and count of branch divergence |
| <code>showWholeGraph: true</code> | Keeps the complete commit graph in the log |

## Git pagers

Two custom pagers are configured:

| Mode | Command |
| --- | --- |
| Normal | <code>delta --dark --paging=never</code> |
| Side-by-side | <code>delta --dark --paging=never --side-by-side</code> |

Both modes use dark colors and let lazygit own the paging lifecycle. Select
the pager using lazygit's pager action; the available action and key are
shown in the in-app key hints for the installed version.

The delta binary is managed by mise. If a pager fails, verify that delta is
available with <code>mise which delta</code> and inspect
<code>.config/lazygit/config.yml</code>.
