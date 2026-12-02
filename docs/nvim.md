# Neovim

Neovim is an optional editor for both the `dev` and `host` profiles. It is
installed with mise and configured in <code>.config/nvim/</code>. The
configuration uses native Lua APIs and the built-in experimental
`vim.pack` package manager rather than a distribution. This first stage
provides editing fundamentals and WhichKey; file search, Git integration,
and language servers will be added separately.

## Installation

Use the normal installer in a fresh or existing dotfiles environment:

```bash
~/dotfiles/install.sh host
# Or, in a container:
~/dotfiles/install.sh dev
```

The installer links <code>~/.config/nvim</code> to the repository and runs
`nvim:sync` during bootstrap. Neovim 0.12.6 is pinned in mise; WhichKey
v3.17.0 is pinned by its exact commit in `nvim-pack-lock.json`.
No separate plugin manager or Nerd Font is needed.

If you already have a Neovim configuration (including a symlink), move or
back it up yourself before installation. The installer refuses to replace
it. If the native package directory
<code>~/.local/share/nvim/site/pack/core/opt</code> (or its XDG equivalent)
contains unrelated plugins, preserve them outside that directory before
syncing. The sync task refuses unmanaged entries. The managed setup uses
the default Neovim app name and <code>~/.config/nvim</code>; other app names
or config directories are not synchronized automatically.

Start the editor from a project directory:

```bash
nvim .
nvim README.md
```

Start with the project-specific mise environment active in the shell.
`EDITOR` and `VISUAL` remain `edit`; Git, lazygit, and yazi editor settings
are unchanged. VS Code can be used alongside Neovim.

## Getting started

Run `:Tutor` inside Neovim for the interactive tutorial. Use arrow keys and
the mouse freely while learning. Press `Esc` before entering a Normal-mode
command.

| Key | Action |
| --- | --- |
| `i` | Enter Insert mode before the cursor |
| `Esc` | Return to Normal mode |
| `v` / `V` | Select characters / lines in Visual mode |
| `h j k l` | Move left, down, up, right |
| `5j` / `3k` | Move by relative line numbers |
| `w` / `b` | Move to next / previous word |
| `yy` / `dd` | Yank / delete a line |
| `p` | Paste from a Vim register |
| `u` / `Ctrl-R` | Undo / redo |
| `/text`, `n`, `N` | Search and navigate matches |
| `:nohlsearch` | Clear search highlighting |
| `:w` | Save |
| `:q` / `:wq` | Quit / save and quit |
| `:q!` | Discard unsaved changes and quit |
| `:help` | Built-in documentation |

Normal mode is for commands, Insert mode for text entry, Visual mode for
selection, and the `:` command line for Ex commands. For example, press
`i`, type a line, press `Esc`, type `:w`, and press Enter.

## Additional keybindings

The leader is Space. Press Space and wait for WhichKey to show available
mappings. WhichKey also provides help for built-in operators and motions.

| Key (Normal mode) | Action |
| --- | --- |
| Space, w | Save |
| Ctrl-S | Save (terminal must pass Ctrl-S through) |
| Space, ? | Show keybindings (plain map listing without WhichKey) |

If Ctrl-S is intercepted by terminal flow control, use `:w` or Space, w.
Ctrl-P and Insert-mode Ctrl-S retain their native meaning. WhichKey uses
text labels without Nerd Font glyphs.

## Files, buffers, and windows

A buffer is an open file; a window displays a buffer. A tab page groups
windows rather than representing a single file.

| VS Code operation | Native Neovim equivalent |
| --- | --- |
| Open file | `:edit path` (Tab completion) |
| Browse directory | `:Explore` (netrw), or `nvim .` |
| Switch editor | `:ls`, `:buffer N`, `:bnext`, `:bprev`, `Ctrl-^` |
| Close editor | `:bdelete` |
| Split editor | `:split`, `:vsplit` |
| Switch split | `Ctrl-W` then `h/j/k/l` |
| Close split | `Ctrl-W` then `c` |
| Search within file | `/pattern` |
| Problem list | `:copen`, `:lopen` (Quickfix / Location List) |
| Terminal | `:terminal`; `Ctrl-\\ Ctrl-N` returns to Normal mode |

Use the existing shell tools for repository search and Git operations at
this stage. For example, run `gcd` and then `nvim .`; use `rgf`, `yazi`,
and `lazygit` in separate WezTerm panes as before.

## Configuration and clipboard

The default colorscheme and native filetype/EditorConfig indentation
settings are retained. Line numbers, mouse input, persistent undo, search
highlighting, and split direction are configured in
<code>lua/config/options.lua</code>.

The unnamed register is not redirected to the OS clipboard. Use `y` and
`p` for internal editing, and `"+y` or `"+p` when the native clipboard
provider is available. Use the terminal paste shortcut in remote
environments; clipboard provider selection and OSC 52 refinements are
planned for a later stage. `:checkhealth vim.provider` can diagnose
available providers.

## Plugin management

Normal startup does not install or update packages. If a plugin is missing
or its checkout differs from the lock, the editor starts with basic
settings and gives a warning. Explicitly synchronize after pulling changes:

```bash
mise run nvim:sync
```

The task installs missing locked plugins and restores mismatched
revisions; it does not update the lockfile. It refuses unrelated or
modified tracked plugin checkouts rather than taking them over. It uses
native `vim.pack` and Git, not a separate plugin manager. Stop other
Neovim instances before synchronizing or updating packages.

Maintainer workflow to add or update a plugin:

1. Change the exact release tag (or commit) in
   <code>lua/config/packages.lua</code>. For a new plugin, add its source,
   name, and version.
2. Restart Neovim. A changed spec may intentionally trigger the basic-mode
   warning until the lock is updated.
3. Explicitly register the changed specs using the native API:
   `:lua vim.pack.add(require("config.packages").specs, { confirm = false })`.
4. Run `:lua vim.pack.update()`, inspect the proposed revisions, and
   write the confirmation buffer with `:w` to apply (or `:q` to cancel).
5. Restart, test the configuration, and review the lockfile diff. Commit
   the spec and lockfile together. To cancel a spec change, restore both
   files and synchronize again.

To remove a plugin, remove its spec and associated configuration,
restart, then explicitly run `:lua vim.pack.del({"plugin-name"})`.
Review and commit the resulting lockfile. To restore a known revision,
restore the spec and lockfile from Git and run `mise run nvim:sync`.
The native help `:help vim.pack` explains these APIs.

## Validation and troubleshooting

```bash
nvim --version
mise run nvim:sync
bash ~/dotfiles/script/check_nvim.sh
```

The check verifies managed config, keymaps, plugin revisions, lock
stability, the default editor, and startup without plugins or Git
transport. CI runs it in both profiles. If a startup error appears,
`nvim --clean` starts without the managed configuration. Use
`:messages`, `:checkhealth`, and `:help vim.pack` to investigate.
If package synchronization fails, check Git/network access and the
checkout paths indicated in the error. Do not delete another configuration
or plugin checkout to fix an error without backing it up first.

For a rough startup timing comparison:

```bash
nvim --clean --headless --startuptime /tmp/nvim-clean.log +qall
nvim --headless --startuptime /tmp/nvim-configured.log +qall
```

The logs contain startup timing only; they do not measure LSP or plugin
installation time. The same configuration is used inside Dev Containers,
where Neovim uses the existing XDG cache and state directories and does
not require a GUI.
