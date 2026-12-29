# Forge with chezmoi

**Local foundation only.** The original Forge editor, lockfile, launchers and
tmux profile still need source verification. This checkout installs optional
shell and Git preferences and reusable agent guidance under `~/forge`.
It leaves your shell startup, editor defaults and global Git configuration alone.
The historical default branch is not a chezmoi bootstrap source.

## Start on a fresh account

Use a standard home layout with Git, SSH, curl, tar, and either sha256sum or
shasum. Set up GitHub SSH access independently. Check for existing files in
`~/.local/share/chezmoi`, `~/.config/chezmoi`, `~/.local/bin/chezmoi` and
`~/forge` before starting. Back up existing work and reconcile any overlap first.

Once the owner has a verified remote candidate, select that branch explicitly.
The clone command is for future onboarding and depends on publication.

```sh
git clone --single-branch --branch forge/bootstrap git@github.com:danielbrownjr/dotfiles.git "$HOME/.local/share/chezmoi"
cd "$HOME/.local/share/chezmoi"
git rev-parse HEAD
```

Compare HEAD with the accepted commit. Review the source, including scripts.
The installer verifies the pinned [upstream release](https://github.com/twpayne/chezmoi/releases/tag/v2.75.0)
for Linux or macOS on amd64 or arm64. It refuses to replace an existing binary.
Skip the install line if you already have a compatible chezmoi.

```sh
sh scripts/install-chezmoi.sh
export PATH="$HOME/.local/bin:$PATH"
sh scripts/test-profile.sh
chezmoi init
chezmoi managed
chezmoi status
chezmoi diff
chezmoi apply --dry-run --verbose
chezmoi apply --error-on-conflict
chezmoi verify
```

The test uses a temporary home to exercise the templates, exclusions, a second
apply, archive restore and rollback. It uses local Git and needs no network.
On Linux the optional shell fragment handles Debian's fdfind command. macOS
renders a Homebrew path for the local CPU. For future Nyx onboarding, verify the
native architecture and review the rendered diff there before applying.
The fixture runs on Linux and does not establish native macOS behavior.

## Daily use

Source `. "$HOME/forge/shell.sh"` in an interactive Bash or Zsh session for
`ll`, `la` and `forge_status`. The `forge_project DIR` helper needs the editor
launcher. Try the Git preferences for one invocation with
`git -c include.path="$HOME/forge/.gitconfig" st`.

Use `chezmoi status`, `chezmoi diff`, `chezmoi apply` and `chezmoi verify`.
For example, `chezmoi edit "$HOME/forge/shell.sh"` edits the shell template.
Add individual non-sensitive files only. Update the target exceptions in
[home/.chezmoiignore](home/.chezmoiignore) and source exceptions in
[.gitignore](.gitignore), then use `chezmoi add "$HOME/forge/FILE"` for a reviewed
plain file. Inspect both the managed inventory and staged diff. Automatic commits
and pushes are disabled. For upgrades verify release digests for each platform,
update the installer pins together, and rerun disposable tests before adoption.

## Agent boundaries

`~/forge/agents/SARA.md` and `~/forge/agents/AGENTS.md` are examples for manual
review. They do not replace active policies. Install and authorize each CLI
separately on each host. Check its command on PATH and review project trust,
sandbox and approvals locally. Keep agent logins, sessions, host overrides,
SSH configuration, identity, caches, binaries and credentials outside Git.

## Recovery and history

Before changing a working profile, keep a private copy of the current files and
record the local Git commit. `chezmoi archive` renders the proposed state and
cannot back up uncommitted edits in your home. Extract backups into an empty
directory and compare before restoring. If a profile change fails, move only
the affected files aside, restore their saved versions, and inspect the diff.
Preserve host-only files separately. The automated test demonstrates this
round trip. To stop using these optional settings, start a new shell and
leave the fragments unsourced.

The candidate has an independent Git root. Preserve the historical default tip
on `legacy` before any future promotion. Keep all existing refs. Do not merge
unrelated roots to create a pull request.
