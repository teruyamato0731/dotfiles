# Git configuration and helpers

The custom Git configuration is stored in
<code>.config/git/dotfiles.gitconfig</code>. mise links the Git configuration directory to <code>~/.config/git</code>.
After installation, run the personal setup task manually in a new shell:

~~~bash
mise -C "$HOME" run setup
~~~

It adds the literal `~/.config/git/dotfiles.gitconfig` to the global
`include.path` only if missing, preserving existing entries. The literal
tilde keeps the include portable across home directories. Git configuration
read errors stop the task rather than being treated as missing entries.

Verify the include with:

~~~bash
git config --global --get-all include.path
~~~

## Author identity

Set your Git author identity yourself when needed:

~~~bash
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
~~~

The setup task does not change either setting. Use project-local Git
configuration instead if different projects need different identities.

## Defaults

- Git uses <code>code --wait</code> as its editor.
- New branches are automatically configured to track their remote when
  pushed.
- Git's normal pager is delta with dark colors, line numbers, hyperlinks, and
  <code>n</code>/<code>N</code> navigation between diff sections.
- Merge conflicts use the <code>zdiff3</code> conflict style.

## GitHub authentication

Git uses GitHub CLI as the credential helper for `github.com`
and `gist.github.com`.

The helper resolves `gh` through `PATH` rather than using an
absolute executable path, so it remains valid across mise-managed
version upgrades.

The manual setup task checks the active account on github.com with
`gh auth status --hostname github.com --active`. If authentication is
unavailable or invalid, it runs
`gh auth login --hostname github.com --git-protocol ssh --web`.
Follow the interactive prompts, including any SSH key prompts. If the active
account is valid, login is skipped and its existing configuration is kept.
Running `gh auth setup-git` is unnecessary because the credential helper
is already configured.

## Aliases

| Command | Action |
| --- | --- |
| <code>git aliases</code> | Print the configured aliases in a sorted list |
| <code>git b</code> | List branches without the pager |
| <code>git graph</code> | Show all branches, tags, remotes, and the commit graph |
| <code>git pp</code> | Pull with pruning |
| <code>git rpull</code> | Pull with rebase |
| <code>git ss</code> / <code>git sp</code> | Stash push including untracked files / pop |
| <code>git fixup [COMMIT]</code> | Select a recent commit with fzf and create a fixup commit |
| <code>git rb [COMMIT]</code> | Select a rebase target with fzf and start an autosquashing interactive rebase |
| <code>git fpush</code> | Push with force-with-lease |
| <code>git undo</code> | Reset HEAD to its parent with mixed reset |
| <code>git linetotal</code> | Count lines in tracked files |

The <code>git amend</code> command is provided by the
<code>bin/git-amend</code> helper. It opens a fzf list of changed files,
supports staging from the selector, and then amends the latest commit without
changing its message.

## Worktrees

<code>git wsw</code> is provided by <code>bin/git-wsw</code>. It:

1. fetches and lists remote branches with fzf;
2. ignores symbolic HEAD entries and branches containing <code>archive</code>
   or <code>wip</code>;
3. creates a sibling directory named
   <code>&lt;repository&gt;.worktrees/&lt;branch-with-slashes-replaced&gt;</code>;
4. opens the worktree in VS Code.

If the worktree already exists, the command opens it without creating a
second copy. The helper expects GitHub-style <code>origin</code> remotes,
<code>fd</code>, fzf, and the <code>code</code> command.

## lazygit and delta

The <code>lg</code> shell function starts lazygit and follows its final
repository directory on successful exit. Its UI-specific settings and pager
choices are described in the [lazygit guide](lazygit.md). Terminal
<code>git diff</code> continues to use delta directly.
