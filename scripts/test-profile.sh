#!/bin/sh
# Local disposable render, conflict protection and recovery test. No network.
set -eu
umask 077
root=$(CDPATH='' cd -- "$(dirname "$0")/.." && pwd)
temp=$(mktemp -d "${TMPDIR:-/tmp}/forge-test.XXXXXXXX")
trap 'rm -rf -- "$temp"' EXIT
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME
export HOME="$temp"
mkdir -p "$HOME/.local/bin" "$HOME/.config" "$HOME/.local/share" "$HOME/forge/config"
source_dir="$HOME/.local/share/chezmoi"
mkdir "$source_dir"
cp "$root/.chezmoiroot" "$source_dir"
cp -R "$root/home" "$source_dir/"
git init -q -b forge/bootstrap "$source_dir"
printf '%s\n' 'local only' > "$HOME/forge/config/host.lua"
printf '%s\n' 'unlisted' > "$source_dir/home/forge/unlisted"
chezmoi init
for target in linux-amd64 linux-arm64 darwin-arm64 darwin-amd64; do
  os=${target%-*}
  arch=${target#*-}
  fixture=$(printf '{"chezmoi":{"os":"%s","arch":"%s"}}' "$os" "$arch")
  chezmoi --override-data "$fixture" status > "$temp/status"
  chezmoi --override-data "$fixture" --no-pager diff > "$temp/diff"
  chezmoi --override-data "$fixture" apply --dry-run --verbose > "$temp/dry"
  chezmoi --override-data "$fixture" apply
  chezmoi --override-data "$fixture" verify
  chezmoi --override-data "$fixture" apply --verbose > "$temp/repeat"
  test ! -s "$temp/repeat"
  test ! -e "$HOME/forge/unlisted"
  test "$(cat "$HOME/forge/config/host.lua")" = "local only"
  git config -f "$HOME/forge/.gitconfig" --get init.defaultBranch | grep -qx main
  cmp "$HOME/forge/agents/AGENTS.md" "$root/home/forge/private_agents/private_AGENTS.md"
  cmp "$HOME/forge/agents/SARA.md" "$root/home/forge/private_agents/private_SARA.md"
  sh -n "$HOME/forge/shell.sh"
  case "$target" in
    linux-*) grep -q fdfind "$HOME/forge/shell.sh" ;;
    darwin-arm64) grep -q /opt/homebrew/bin "$HOME/forge/shell.sh" ;;
    darwin-amd64) grep -q /usr/local/bin "$HOME/forge/shell.sh" ;;
  esac
  echo "$target verified"
done
chezmoi apply
chezmoi archive --format=tar.gz --output "$temp/profile.tar.gz" "$HOME/forge"
mv "$HOME/forge" "$temp/saved"
tar -xzf "$temp/profile.tar.gz" -C "$HOME"
test ! -e "$HOME/forge/config/host.lua"
chezmoi verify
mv "$HOME/forge" "$temp/recovered"
mv "$temp/saved" "$HOME/forge"
chezmoi verify
echo 'Archive restore and rollback verified'
