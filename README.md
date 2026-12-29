# Forge with chezmoi

Use **`forge/bootstrap`** for this candidate. It starts a separate Git history.
`legacy` preserves the historical default tip. The historical default branch
does not install this profile.

[chezmoi](https://www.chezmoi.io/) manages the [Forge profile](home/forge),
including the [LazyVim](https://www.lazyvim.org/) configuration, 38 plugin
revisions, tmux settings, launchers, tool manifests and optional shell, Git and
agent files. `forge` runs Neovim with `NVIM_APPNAME=forge`. `forge-mux` uses
the separate tmux server named `forge`. Your login shell, normal editor, Git
identity and existing tmux server keep their own configuration.

## Fresh account

Use a standard home layout and an independently authorized GitHub SSH key.
Check the host key first. You need Git, SSH, Bash, Python 3.9+ with venv, curl,
tar, SHA-256 tools, tmux, LazyGit, ripgrep, fd or fdfind, fzf and a C compiler.
Linux uses xz. The extended setup also uses Go, make, unzip and an existing
rustup for Rust. Install clangd separately if you need C/C++ language support.

Check for existing `~/forge`, `~/.config/forge`, both launcher paths,
chezmoi configuration/source and Forge data before starting. Back up existing
work and reconcile overlap first. Use these commands on a fresh account.

```sh
git clone --single-branch --branch forge/bootstrap git@github.com:danielbrownjr/dotfiles.git "$HOME/.local/share/chezmoi"
cd "$HOME/.local/share/chezmoi"
git rev-parse HEAD
```

Compare HEAD with the reviewed candidate. Inspect the scripts before running.
Skip the first line if a compatible chezmoi already exists.

```sh
sh scripts/install-chezmoi.sh
export PATH="$HOME/.local/bin:$PATH"
sh scripts/test-profile.sh
chezmoi init
chezmoi managed
chezmoi status
chezmoi --no-pager diff
chezmoi apply --dry-run --verbose
chezmoi apply --error-on-conflict
chezmoi verify
"$HOME/forge/install.sh"
"$HOME/forge/install.sh" extras
forge --headless '+lua print(LazyVim.config.version)' +qa
```

The [installer](scripts/install-chezmoi.sh) checks a pinned upstream
[chezmoi v2.75.0](https://github.com/twpayne/chezmoi/releases/tag/v2.75.0)
archive and refuses to replace an existing user binary. Applying writes files
under `~/forge`. A guarded [link helper](home/forge/executable_links) connects
`~/.config/forge` to `~/forge/config` and `~/.local/bin/{forge,forge-mux}`
to their namesakes in `~/forge`. It refuses occupied paths and foreign links.

The [tool bootstrap](home/forge/executable_install.sh) installs private Neovim,
Node, Python debugging and language tools, then checks out locked plugins over
SSH. On Ubuntu 26.04 amd64 it also downloads and extracts helper packages under
`~/forge/deps` without system installation. The optional `extras` pass adds
Go tools, an isolated Rust toolchain when rustup is present, Mason packages and
parsers. Go may download its required compiler. LazyVim can provision missing
parsers and Mason tools on first use. Registries and compiler availability matter.

## Work and maintain

Run `forge .` or `forge file.py` in a project. Run `forge-mux` for the persistent
`dev` session or `forge-mux NAME` for a named one. Use Ctrl-b then d to detach
and the same command to reattach. Ctrl-b then e opens Forge, a opens Codex,
and v splits the window. Inside Forge, Space gg opens LazyGit, Space ac opens
Codex and Space aa selects an agent. Visual Space Y copies via OSC 52 where
the terminal allows it.

In Insert mode, type `jk` or `kj` within 300 ms to return to Normal mode.
To insert either pair literally, pause longer than 300 ms between keys.
The 300 ms mapping timeout (`timeoutlen`) also applies to other key sequences.

For an optional shell session use `. "$HOME/forge/shell.sh"`. Try the Git
fragment with `git -c include.path="$HOME/forge/.gitconfig" st`.
Source `. "$HOME/forge/env"` only in a dedicated toolchain shell.

```sh
chezmoi status
chezmoi diff
chezmoi edit "$HOME/forge/tmux.conf"
chezmoi apply --dry-run --verbose
chezmoi apply --error-on-conflict
chezmoi verify
```

Review each new file. Add its target to [home/.chezmoiignore](home/.chezmoiignore)
and its source to [.gitignore](.gitignore), then use `chezmoi add` on that
individual path. Edit executable attributes and templates in source.
Inspect the staged diff and scan the result. Auto-commit and auto-push are off.

[versions.txt](home/forge/versions.txt) records the original Linux baseline.
For upgrades, review [release digests and dependency locks](home/forge/manifests)
together with [lazy-lock.json](home/forge/config/lazy-lock.json). Test updates
in a disposable home. Keep plugin names and SSH URLs in sync. Move mismatched
tools or dirty checkouts aside for review before reprovisioning. Run
`sh scripts/test-profile.sh` to test both OS templates, link conflicts,
idempotence, archive restore and rollback without installing dependencies.

## Local choices and recovery

Linux and macOS use the local OS and architecture to select binaries. Linux
can alias fdfind to fd. macOS selects a Homebrew path for the CPU in the
optional shell fragment. On a future Nyx setup verify the native architecture,
GitHub SSH access, developer tools and the rendered diff first. Only Linux
has been tested natively. Keep optional `~/forge/config/host.lua` private.

Install each agent CLI separately and authenticate locally. Verify its command
on PATH, project trust and approvals. The [two instruction examples](home/forge/private_agents)
are for manual review. No global policies, logins, history, SSH state, host
overrides, caches or tool binaries belong in this repository.

Before changing a working installation, save local edits, host overrides and the
source revision separately. With a clean profile run this from the checkout.

```sh
python3 -I scripts/portable.py
```

This creates `~/forge/portable.tar.gz` from verified managed entries, checks the
contents and prints SHA-256. Pass a new output path for later snapshots. Keep a
private copy elsewhere. The archive is for the same platform. Test recovery in
an empty directory with `tar -xzf "$HOME/forge/portable.tar.gz" -C "$empty"`
after setting `empty` to that directory. Compare with the expected files.

To roll back, close Forge sessions, run `~/forge/links off`, move the affected
tree aside, restore the saved revision and files, then run `~/forge/links`.
A full chezmoi apply also repairs missing links. Restore local overrides
separately. Rerun the bootstrap if tools need reinstalling. Keep the previous
tree until startup, links and `chezmoi verify` pass.

The editor configuration adapts [LazyVim Starter](https://github.com/LazyVim/starter)
under its [Apache 2.0 license](home/forge/config/LICENSE).
