# Neovim

Neovim is an optional editor for both the `dev` and `host` profiles. It is
installed with mise and configured in <code>.config/nvim/</code>. The
configuration uses native Lua APIs and the built-in experimental
`vim.pack` package manager rather than a distribution. It provides editing
fundamentals, WhichKey, fzf-lua search, Oil file management, Gitsigns, and
a lualine statusline, Treesitter highlighting, and native LSP/completion for C, C++, Python, and TOML.
Other languages will be introduced separately.

## Installation

Use the normal installer in a fresh or existing dotfiles environment:

```bash
~/dotfiles/install.sh host
# Or, in a container:
~/dotfiles/install.sh dev
```

The installer links <code>~/.config/nvim</code> to the repository and runs
`nvim:sync` during bootstrap. Neovim 0.12.6 is pinned in mise. Plugins are pinned by exact commits in
`nvim-pack-lock.json` (release tags for WhichKey, Oil, Gitsigns, and
nvim-lspconfig; commit
pins for fzf-lua and lualine). The existing mise-managed fzf, fd, rg and
bat tools are reused. No separate plugin manager or Nerd Font is required.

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
| Space, y + motion / Space, y, y | Yank to system clipboard |
| Space, Y | Yank current line to system clipboard |
| Space, t, t | Open terminal split at project root |
| Ctrl-S | Save (terminal must pass Ctrl-S through) |
| Space, ? | Show keybindings (plain map listing without WhichKey) |
| Space, f, f | Find project files |
| Space, f, g | Search project text with ripgrep |
| Space, f, b | Find open buffers |
| Space, f, r | Recent files |
| Space, f, h | Search help tags |
| Space, f, . | Resume last picker |
| Space, e | Open Oil in the current file directory |
| Space, g, g | Git status picker |
| Space, g, p | Preview changed hunk |
| Space, g, b | Blame current line |
| Space, g, d | Diff against index |
| Space, g, s | Stage or unstage hunk |
| `]c` / `[c` | Next / previous change (tracked files) |
| `gd` / `gD` | Definition / declaration when supported |
| `K` | Hover documentation |
| `grr` / `gri` / `grn` | References / implementation / rename (native LSP) |
| Space, c, a | Code action |
| Space, c, r | Rename symbol |
| Space, c, f | Format current buffer (manual) |
| Space, c, d | Line diagnostics |
| Space, c, q | Diagnostics to quickfix |
| `]d` / `[d` | Next / previous diagnostic |

If Ctrl-S is intercepted by terminal flow control, use `:w` or Space, w.
Ctrl-P and Insert-mode Ctrl-S retain their native meaning. WhichKey uses
text labels without Nerd Font glyphs.

## Files, buffers, and windows

A buffer is an open file; a window displays a buffer. A tab page groups
windows rather than representing a single file.

| VS Code operation | Native Neovim equivalent |
| --- | --- |
| Open file | `:edit path` (Tab completion) |
| Browse directory | `:Oil`, Space, e, or `nvim .` (netrw with `:Explore` in fallback mode) |
| Switch editor | `:ls`, `:buffer N`, `:bnext`, `:bprev`, `Ctrl-^` |
| Close editor | `:bdelete` |
| Split editor | `:split`, `:vsplit` |
| Switch split | `Ctrl-W` then `h/j/k/l` |
| Close split | `Ctrl-W` then `c` |
| Search within file | `/pattern` |
| Problem list | `:copen`, `:lopen` (Quickfix / Location List) |
| Terminal | `:terminal` or Space, t, t; `Ctrl-\\ Ctrl-N` returns to Normal mode |

### Terminal and external CLI tools

Space, t, t opens a bottom split with a native terminal at the current
file's nearest Git root (or the current working directory if no Git root
is found). Only the terminal window's working directory is changed.
Run the usual CLI commands in that shell. Use Ctrl-\\ then Ctrl-N to
return to Normal mode, Ctrl-W then h/j/k/l to switch windows, and
`exit` to end the shell. Terminal-mode Esc is not remapped.

WezTerm remains the preferred place to run long-lived shells, Codex,
Yazi and lazygit in separate panes or tabs, including in Dev Containers.
Use the existing Alt-H/J/K/L, Alt-Enter, Alt-Shift-Enter and Ctrl-Shift-G
bindings. Oil and the Git picker remain available inside Neovim.
No terminal, file manager or lazygit plugin is added; existing shell
integrations and EDITOR/VISUAL remain unchanged.

### Project search

Use Space, f, f for fuzzy file names or Space, f, g for live text search.
Both use the current file's nearest Git root, including worktrees; if
there is no Git root, they use the current window's working directory.
For unnamed or special buffers, root discovery starts at that directory.
Hidden files are included but Git ignore rules still apply, and .git/.jj
metadata is excluded. Enter opens a selection, Esc closes the picker,
and Ctrl-V / Ctrl-S open a vertical / horizontal split inside fzf-lua.
The global Normal-mode Ctrl-S save and Ctrl-P remain unchanged.
fzf-lua manages the picker process; the existing shell FZF_* variables
and shell bindings are not modified.

### Oil file management

Oil displays a directory as an editable buffer. In an Oil buffer:

| Key | Action |
| --- | --- |
| Enter | Open file or directory |
| `-` | Parent directory |
| `g.` | Toggle hidden files |
| `gP` | Preview file |
| `gS` | Open in vertical split |
| `g?` | Oil-specific help |
| `:w` / Space, w / Ctrl-S | Review and apply file operations |

Edit a filename to rename it, insert a new line to create a file (append
a slash for a directory), or delete its line to remove an entry. Changes
are applied only on write, with confirmation; deletions are permanent,
not moved to trash. Review the confirmation carefully. Before writing,
undo with `u` or discard edits with `:q!`. Oil's default Ctrl-P and
Ctrl-S shortcuts are disabled to preserve the editor mappings. No file
icon plugin is required.

### Git and statusline

Gitsigns marks changes in the sign column for tracked files. Use
`]c` / `[c` to navigate, Space, g, p to preview, and Space, g, s to
stage or unstage a hunk. The hunk mappings are buffer-local; native diff
motions are retained in diff windows. Use `:Gitsigns reset_hunk` only
when you deliberately want to discard changes; there is no reset
shortcut. The Git status picker is intended for reviewing changed files,
with its direct stage/unstage/reset shortcuts disabled. For repository-wide
operations, continue using lazygit, Git CLI, or VS Code.

Lualine shows mode, branch, diff counts, diagnostics (when available),
relative file path, encoding, file format/type, and cursor location in
a shared statusline. It follows Neovim's stock colorscheme and does not
require a Nerd Font. Automatic blame is disabled; language servers start
only for matching buffers.

The existing shell tools remain useful: run `gcd` and then `nvim .`, or
use `rgf`, `yazi`, and `lazygit` in separate WezTerm panes.

## C/C++ and Python development

The shared APT and mise configurations install:

| Tool | Version | Purpose |
| --- | --- | --- |
| clangd | 22.x (APT) | C/C++ language server and clang-format-based formatting |
| ty | 1.0.0 | Python type analysis, navigation, hover and completion |
| Ruff | 0.17.6 | Python lint, code actions, import organization and formatting |

clangd uses the Ubuntu 26.04 `clangd-22` APT package declared in
mise `[bootstrap.packages]`. The LSP config
explicitly launches `clangd-22`; the major version is selected while
patch updates follow Ubuntu's package repositories. No extra APT source,
unversioned symlink or update-alternatives setup is required.
ty and Ruff use aqua and standalone Rust binaries. No additional Python
environment or Node.js installation is required for the servers.
nvim-lspconfig v2.13.0 supplies configuration data only. Neovim uses
`vim.lsp.config` and `vim.lsp.enable`; no Mason or third-party completion
engine. Only available servers are enabled, and they start for matching
buffers rather than at every editor startup.

After updating existing dotfiles, install the new tools and sync plugins:

```bash
mise -C "$HOME" bootstrap packages apply --manager apt --yes
mise -C "$HOME" install
mise -C "$HOME" run nvim:sync
```

The full installer still performs these operations for fresh environments.

### C and C++

Configure the actual project build to generate a compilation database.
For a CMake project, for example:

```bash
cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
```

clangd searches for compile_commands.json in ancestor directories and
conventional build directories. If needed, expose the actual build database
via a project-local .clangd setting (CompilationDatabase: build) or a
symlink, taking care not to overwrite an existing database. Respect
the project's build flags, compiler and include directories; this setup
does not globally specify a C++ standard or query-driver allowlist.
Projects using a different build system or cross compiler should supply
their own compilation database and any required clangd configuration.

Use `:LspClangdSwitchSourceHeader` to switch a source/header pair.
Formatting uses clangd's built-in formatting and the project's .clang-format.
The repository's example C++ style is not forced onto unrelated projects.

### Python

Use the project's own interpreter and dependencies. For uv projects:

```bash
uv sync --locked
uv run --locked nvim .
```

ty discovers the active Python environment or a project-root .venv by
default. For a nonstandard interpreter, configure `environment.python`
in ty.toml or `[tool.ty.environment]` in pyproject.toml. Type-checking
rules belong in ty.toml or the project's `[tool.ty]` configuration;
Pyright-specific settings are not automatically translated.
Ruff respects project Ruff configuration. Project-local ty and Ruff
executables can take precedence through the active environment's PATH.
Open Neovim from the intended mise/uv environment to use project-pinned
tool versions.
The global tools are fallback development utilities, not substitutes for
project CI or locked dependency checks.

Python hover and completion come from ty; Ruff owns formatting
and import organization. Both may report diagnostics (some overlap is
possible). No global ty or Ruff rule overrides are set.

## TOML development

Tombi 1.11.3 is installed via aqua in both profiles. It provides TOML
completion, diagnostics, schema support and formatting. Project-specific
settings belong in `tombi.toml` or other supported project configuration.
Tombi can fetch remote schema catalogs; use project-local schemas or
`[schema]` with `enabled = false` when appropriate for an offline project.
The integration test uses a fixture with schema validation disabled.

The existing mise executable provides a supplemental LSP (`mise lsp`).
It attaches only to mise config filenames, including profile configs in
a `mise/` or `.mise/` directory and their `conf.d/` files. Completion,
hover and formatting are disabled on this client to avoid competing with
Tombi. Task navigation, mise-specific diagnostics and code actions remain
available; some diagnostic overlap is possible. If mise is not on PATH,
Tombi still works. See the [mise LSP documentation](https://mise.jdx.dev/ide-integration.html#language-server).

Tombi is also available independently of Neovim:

```bash
tombi lint path/to/file.toml
tombi format --check path/to/file.toml
```

No new global formatting or lint policy is imposed. Lua, Markdown, Bash,
YAML and JSON language servers are deferred. No new system packages,
Node.js runtime, or Neovim plugins are required by this change.

### Completion and editing

In Insert mode, completion triggers on server-provided trigger characters
(e.g. a member access dot). Request suggestions explicitly with Ctrl-Space
or native Ctrl-X Ctrl-O. Navigate with Ctrl-N / Ctrl-P, accept with Ctrl-Y,
and dismiss with Ctrl-E. Ctrl-S retains native signature help in Insert
and Select mode. Tab and Enter keep their usual behavior; the menu does
not automatically select an item.

Use native LSP commands for references (`grr`), implementation (`gri`),
rename (`grn`), and code actions (`gra`). Ctrl-O returns to a previous
jump location. The Code group in WhichKey exposes additional aliases.

Diagnostics use text signs, underline and virtual text. Use `]d` / `[d`
to navigate or Space, c, d to inspect the current line. The statusline
shows diagnostic counts.

Format explicitly with Space, c, f. Only the designated formatter is used
(clangd for C/C++, Ruff for Python, Tombi for TOML).
Formatting changes the buffer, not
the file on disk until you save. There is no format-on-save, automatic
import sorting or automatic code action. The existing project's formatting
and lint commands remain useful independently.

Use `:checkhealth vim.lsp` to inspect active clients and
`:lsp restart` to restart clients after changing configuration.
Run `:set filetype?` and check the server executable with
`:echo executable("clangd-22")` (or the relevant server) if attachment fails.

## Treesitter highlighting

The native Treesitter highlighter uses a locked nvim-treesitter checkout
(main API) and tree-sitter CLI 0.27.2 from aqua. Additional parsers are
C, C++, Python, Bash, TOML, YAML, JSON and KDL. Lua and Markdown use the
Neovim-bundled parsers. JSONC and zsh retain normal syntax highlighting.
No extra language servers, Node.js or APT packages are introduced.

After pulling changes, close other Neovim instances and run:

```bash
mise -C "$HOME" install
mise -C "$HOME" run nvim:sync
```

Bootstrap also runs the same synchronization task. Parser binaries and
queries are installed in `stdpath("data")/dotfiles-treesitter`, separate
from ordinary user parser installations. Their source revisions are
defined by the locked plugin. Sync repairs missing/stale parsers and
queries; normal startup never downloads or builds them. If the set is
incomplete, the managed parser path is not activated and native
highlighting remains available. Use `:checkhealth nvim-treesitter`,
`:InspectTree` and `:Inspect` to investigate highlighting. Do not use
`:TSInstall` / `:TSUpdate` to change the managed set; use the sync task
instead. Revisions, not byte-identical compiler output, are reproducible.

Inspired by the [mise Neovim Cookbook](https://mise.jdx.dev/mise-cookbook/neovim.html),
mise config `run` strings support Bash and multiline Python/Bash
shebangs; other TOML files are not affected. Bash task comments with
MISE and USAGE metadata highlight as TOML and KDL respectively, one
comment line at a time.
No custom indentation, folding, text objects or automatic formatting
are added.

## Configuration and clipboard

The default colorscheme and native filetype/EditorConfig indentation
settings are retained. Line numbers, mouse input, persistent undo, search
highlighting, and split direction are configured in
<code>lua/config/options.lua</code>.

The unnamed register is not redirected to the OS clipboard. Use `y` and
`p` for internal editing. To copy explicitly to the system clipboard:

- Normal mode: Space, y followed by a motion (for example `iw`), or
  Space, y, y for a line. Space, Y also copies a line.
- Visual mode: select text and press Space, y.
- The native `"+y` and `"+yy` commands remain available.

Nvim normally discovers its clipboard provider (Wayland/X11 tools when
installed, or terminal OSC 52 when detected). In a WezTerm session
(`TERM_PROGRAM=WezTerm`) without a display clipboard tool, outside tmux
or screen, the config explicitly selects the bundled OSC 52 copy
functions. This also covers the existing WezTerm Docker tabs, which
already pass TERM_PROGRAM. No clipboard sockets or helper packages
are required. Existing explicit `g:clipboard` overrides are respected.

WezTerm ignores OSC 52 clipboard read requests. The copy-only provider
warns and returns no data on an explicit clipboard read, instead of
waiting for a response or pretending that cached text is the system
clipboard. Use Ctrl-Shift-V in WezTerm to paste (Insert mode is useful
for text insertion); use `p` to paste the internal register. When a
native GUI provider is available, `"+p` works as usual. Other terminals
and SSH sessions without a known TERM_PROGRAM retain Nvim's native
provider detection; remote clipboard writes depend on terminal support
and policy. Terminal multiplexers may require their own configuration.

Use `:checkhealth vim.provider` to inspect the active provider. See
[`clipboard-osc52`](https://neovim.io/doc/user/provider.html#clipboard-osc52)
and [WezTerm escape sequences](https://wezterm.org/escape-sequences.html)
for details. Actual host clipboard behavior needs an interactive test.

## Plugin management

Normal startup does not install or update packages. If a plugin is missing
or its checkout differs from the lock, the editor starts with basic
settings and gives a warning. Explicitly synchronize after pulling changes:

```bash
mise run nvim:sync
```

The task installs missing locked plugins and restores mismatched
revisions, then synchronizes the managed Treesitter parsers. It does not update the lockfile. It refuses unrelated or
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

The check verifies parser loading, highlighting queries, mise injections,
and no curl downloads during synchronized parser checks, plus managed
config, keymaps, plugin revisions, lock
stability, the default editor, startup without plugins or Git transport,
plugin setup and keymaps, and a disposable Git repository for Gitsigns
attachment, root discovery, and Oil buffer checks. A separate LSP test checks real server attachment,
completion mappings, manual formatting, no format on save, and diagnostic
publication. A separate TOML test covers Tombi attachment, diagnostics,
manual formatting, no format-on-save, and supplemental mise capabilities.
The interactive fzf
picker and file mutations are not exercised by the headless test. CI
runs it in both profiles. If a startup error appears,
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
