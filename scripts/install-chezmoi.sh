#!/bin/sh
# Install a pinned release in the current user's bin directory, without replacing anything.
set -eu
umask 077
version=2.75.0
case $(uname -s) in
  Linux) os=linux ;;
  Darwin) os=darwin ;;
  *) echo 'Expected Linux or macOS' >&2; exit 2 ;;
esac
case $(uname -m) in
  x86_64|amd64) arch=amd64 ;;
  arm64|aarch64) arch=arm64 ;;
  *) echo 'Unsupported architecture' >&2; exit 2 ;;
esac
case "$os-$arch" in
  linux-amd64) digest=b98d9f3b398399417924a8f999b36a3bad6f970d0758897f7299abf437e18f84 ;;
  linux-arm64) digest=e591b245c90a553ca7c5cdf124db4f91fecce93a7e1d8ebdb7bc9cca07143133 ;;
  darwin-amd64) digest=a18794438c8ab013783aeaab29fe88469829afbb87ac8ce83afd4bd53cfa37f1 ;;
  darwin-arm64) digest=685845cb4018e9c99c6ab3aa8d14bef095f2d3eef74daf18bf88001bd69de013 ;;
esac
bin="$HOME/.local/bin"
if [ -e "$bin/chezmoi" ] || [ -L "$bin/chezmoi" ]; then
  echo 'Review existing ~/.local/bin/chezmoi before installing.' >&2
  exit 1
fi
mkdir -p "$bin"
work=$(mktemp -d "$bin/.chezmoi-install.XXXXXXXX")
trap 'rm -f "$work/release.tgz" "$work/chezmoi"; rmdir "$work"' EXIT
asset="chezmoi_${version}_${os}_${arch}.tar.gz"
curl -fsSL --proto '=https' --proto-redir '=https' -o "$work/release.tgz" \
  "https://github.com/twpayne/chezmoi/releases/download/v$version/$asset"
(
  cd "$work"
  if command -v sha256sum >/dev/null; then
    printf '%s  release.tgz\n' "$digest" | sha256sum -c -
  else
    printf '%s  release.tgz\n' "$digest" | shasum -a 256 -c -
  fi
  tar -xzf release.tgz chezmoi
  chmod 755 chezmoi
  ./chezmoi --version
  ln chezmoi "$bin/chezmoi"
)
