#!/bin/bash
# Run after chezmoi apply, or after a same-platform restore of portable.tar.gz.
set -euo pipefail
umask 077
cd "$HOME/forge"
# shellcheck source=/dev/null
. ./env
case ${1:-core} in
  core) ;;
  extras)
    for cmd in go make cc; do
      command -v "$cmd" >/dev/null || { echo "Missing $cmd" >&2; exit 1; }
    done ;;
  *) echo 'Usage: install.sh [core|extras]' >&2; exit 2 ;;
esac
./links

# On the original Ubuntu base use the package index only for downloads.
# Extract into a new tree without changing the host package database.
if [[ $FORGE_PLATFORM == linux-amd64 && ! -e deps && ! -L deps ]] &&
   grep -qx 'ID=ubuntu' /etc/os-release && grep -qx 'VERSION_CODENAME=resolute' /etc/os-release; then
  (
    work=$(mktemp -d "$F/.debs.XXXXXXXX")
    trap 'rm -rf -- "$work"' EXIT
    cd "$work"
    apt-get download unzip clang-format clang-format-21 shellcheck shfmt
    for pkg in *.deb; do dpkg-deb -x "$pkg" extracted; done
    mv extracted "$F/deps"
  )
fi
# Install verified Neovim, Node, Ruff and tree-sitter, then the locked CLI tools
# and plugin checkouts. Keep all downloads separate from managed configuration.
python3 -I manifests/provision.py
if [[ "${1:-core}" == extras ]]; then
  # Optional language tools from the original Linux bootstrap.
  export GOBIN="$F/bin" GOPATH="$F/tools/go" GOCACHE="$F/tools/go-cache"
  export GOPROXY=https://proxy.golang.org
  for module in golang.org/x/tools/gopls@v0.25.0 github.com/go-delve/delve/cmd/dlv@v1.28.0; do
    cmd=${module##*/}
    dest="$GOBIN/${cmd%@*}"
    if [[ -e $dest || -L $dest ]]; then
      if [[ ! -f $dest || ! -x $dest || -L $dest ]] ||
        ! go version -m "$dest" | awk -v pkg="${module%@*}" -v ver="${module#*@}" '
          $1 == "path" && $2 == pkg { path_ok = 1 }
          $1 == "mod" && $3 == ver { version_ok = 1 }
          END { exit !(path_ok && version_ok) }'; then
        echo "Check existing $dest" >&2
        exit 1
      fi
    else
      go install "$module"
    fi
  done
  # Reuse an independently installed rustup without editing any shell startup.
  rustup=$(command -v rustup || printf '%s' "$HOME/.cargo/bin/rustup")
  if [[ -x $rustup ]]; then
    "$rustup" toolchain install 1.101.0 --no-self-update --profile minimal -c rust-analyzer,rustfmt,clippy
    mkdir -p "$CARGO_HOME/bin"
    for cmd in rustc cargo rust-analyzer rustfmt clippy-driver cargo-clippy; do
      target=$("$rustup" which --toolchain 1.101.0 "$cmd")
      link="$CARGO_HOME/bin/$cmd"
      if [[ $(readlink "$link" || :) != "$target" ]]; then ln -s "$target" "$link"; fi
    done
  else
    echo 'No user rustup found. Rust tools skipped.' >&2
  fi
  nvim --headless '+lua dofile(vim.env.F .. "/manifests/extras.lua")' +qa
fi
