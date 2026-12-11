# CLI tools and common workflows

The installer provides a small Ubuntu base system and uses mise for the
versioned command-line tools. The shared tool list is defined in
<code>.config/mise/config.toml</code>, so both the <code>dev</code> and
<code>host</code> profiles receive the same development tools. The
<code>host</code> profile adds physical-host components such as fonts, tio,
and WezTerm.

## Bootstrap and profiles

To reapply the mise configuration and setup tasks to an existing installation,
select the appropriate profile:

```bash
mise -C "$HOME" -E dev bootstrap
mise -C "$HOME" -E host bootstrap
```

The dev profile uses the shared configuration; host additionally loads
`config.host.toml`. The built-in bootstrap applies the declarative resources
and then runs the selected `bootstrap` task.

To rerun only the additional setup tasks after packages, tools and dotfiles
are in place:

```bash
mise -C "$HOME" run bootstrap:dev
mise -C "$HOME" run bootstrap:host
```

The host task depends on the dev task and adds fonts, tio and WezTerm.
Running it directly does not activate the host configuration or apply
mise's declarative bootstrap resources.

## Personal setup

After installation, run the following command manually in a new shell:

```bash
mise -C "$HOME" run setup
```

This interactive task registers the shared Git configuration and authenticates
with GitHub CLI when needed. Neither bootstrap profile, the installer, nor
Docker and Dev Container builds run it automatically. See the
[Git guide](git.md) for the details and optional author identity settings.

## Tool groups

The main groups installed by this repository are:

| Group | Tools |
| --- | --- |
| Ubuntu packages | bash-completion, zsh, git, curl, gpg, file, unzip, 7zip, tree, htop, and jq |
| C/C++ development (APT via mise bootstrap) | build-essential, cmake, libgtest-dev, ccache, clangd-22, and clang-format-22 |
| File and text tools | eza, bat, ripgrep (<code>rg</code>), fd, bottom (<code>btm</code>), and jq |
| GitHub and repository tools | GitHub CLI (<code>gh</code>), ghq, delta, lazygit, act, and fzf |
| Development tools | mise, uv, edit, Neovim, ty, Ruff, Tombi, Tree-sitter CLI, and Starship |
| Terminal file management | Yazi |

C/C++ development packages are declared in `[bootstrap.packages]` in the
shared mise configuration and installed through APT during bootstrap. Both
profiles retain the existing compiler, CMake, GoogleTest, and ccache packages.
clangd and clang-format select LLVM major version 22; patch releases follow
Ubuntu's repositories. Existing project-specific compiler, build, and library
requirements still belong in each project. The `latest` declarations install
missing packages; ordinary bootstrap does not upgrade every installed package.

To apply the C/C++ package declarations to an existing installation:

```bash
mise -C "$HOME" bootstrap packages apply --manager apt --yes
mise -C "$HOME" bootstrap packages status --missing
clangd-22 --version
clang-format-22 --version
```

Versions of mise-managed tools are pinned in the mise configuration. Use <code>mise ls</code> to
inspect the active versions and <code>mise which COMMAND</code> to locate the
binary selected by mise.

Tombi is also available as a standalone TOML development tool:
`tombi lint file.toml` and `tombi format --check file.toml`.
Its version is pinned through aqua. Project-specific formatting and lint
configuration remains project-owned; see [Neovim](nvim.md) for LSP usage.

## Shell aliases

The shared aliases are available in Bash and zsh:

| Alias | Expansion | Use |
| --- | --- | --- |
| <code>ls</code> | <code>eza --group-directories-first --icons</code> | Colored directory listing |
| <code>ll</code> | <code>ls -l --git</code> | Long listing with Git status |
| <code>la</code> | <code>ls -la --git</code> | Long listing including hidden files |
| <code>lt</code> | <code>ls -l --tree --git</code> | Tree listing with Git status |
| <code>grep</code> | <code>grep --color=auto</code> | Colored grep output |
| <code>cat</code> | <code>bat --paging=never</code> | Syntax-highlighted file output without a pager |

The default editor environment is <code>edit</code>. Git itself is configured
to use <code>code --wait</code>; see the [Git guide](git.md) for the
distinction. Use <code>nvim</code> explicitly for the Neovim environment;
see the [Neovim guide](nvim.md).

## Repository and search workflows

The following commands and shell functions are available after shell setup.

### Shell functions

The functions <code>gcd</code>, <code>y</code>, and <code>lg</code> are defined in
<code>.config/shell/functions.sh</code> and sourced by Bash and zsh:

| Command | Usage |
| --- | --- |
| <code>gcd [QUERY]</code> | Select a ghq repository with fzf and change to it. Press <code>Ctrl-O</code> in the selector to open the repository in VS Code. |
| <code>y [ARGS...]</code> | Start Yazi and apply its final directory to the current shell; see the [Yazi guide](yazi.md). |
| <code>lg [ARGS...]</code> | Start lazygit and follow its final repository directory on successful exit; see the [lazygit guide](lazygit.md). |

### Commands under <code>~/dotfiles/bin</code>

These commands are available through the mise-managed PATH:

| Command | Usage |
| --- | --- |
| <code>gg [QUERY]</code> | Search the authenticated user's GitHub repositories and clone the selected repository with ghq. Authenticate first using the personal setup task or <code>gh auth login</code>. |
| <code>gsw [QUERY]</code> | Select a local or remote branch and switch to it. Press <code>Ctrl-Q</code> to create a new branch from the current query. |
| <code>git wsw [QUERY]</code> | Select a remote branch, create a sibling worktree, and open it in VS Code. Existing worktrees are reused. |
| <code>rgf [QUERY...]</code> | Interactively search files with ripgrep and fzf, preview the selected line with bat, and press <code>Ctrl-O</code> to open it in VS Code. |
| <code>bathelp COMMAND [ARG...]</code> | Render a command's help output with bat. |
| <code>batdiff</code> | Show the current Git diff through bat. |
| <code>cab USERNAME</code> | Generate a GitHub Co-Authored-By trailer for a user. |

The fzf selectors use a reverse layout and previews by default. The
keybindings shared with the shell are documented in
[Bash, zsh, and fzf](shell.md).

## Standalone tools

The remaining tools keep their upstream command-line interfaces:

- Use <code>gh</code> for GitHub operations and authentication.
- Use <code>ghq list</code> and <code>ghq get</code> for repository management.
- Use <code>btm</code> for an interactive resource monitor.
- Use <code>uv</code> for Python environments and package execution.
- Use <code>act</code> to run GitHub Actions locally when Docker access is
  available. mise installs the standalone binary; no gh-act extension is
  required.
- Use <code>yazi</code> or the <code>y</code> wrapper for terminal file
  management.

The more specialized configuration is documented separately:
[Git](git.md), [lazygit](lazygit.md), [Yazi](yazi.md), and
[WezTerm](wezterm.md).
