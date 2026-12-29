#!/bin/sh
# Run with sh scripts/test-profile.sh. Requires chezmoi, Git, Bash, tar and Python 3.
# Render and recover a temporary home without installing tools or contacting GitHub.
set -eu
umask 077
root=$(CDPATH='' cd -P -- "$(dirname "$0")/.." && pwd)
temp=$(mktemp -d /tmp/forge-test.XXXXXXXX)
trap 'rm -rf -- "$temp"' EXIT
temp=$(CDPATH='' cd -P -- "$temp" && pwd)
export HOME="$temp/test home"
cd "$temp"
mkdir -p "$HOME/.local/bin" "$HOME/.config" "$HOME/.local/share" "$HOME/forge/config"
chmod 775 "$HOME/.local"
chmod 750 "$HOME/.config"
chmod 755 "$HOME/.local/bin"
source_dir="$HOME/.local/share/chezmoi"
mkdir "$source_dir"
cp "$root/.chezmoiroot" "$source_dir"
cp -R "$root/home" "$source_dir/"

# Do not inherit an active repository, personal settings or XDG overrides.
isolated() {
  env -i HOME="$HOME" PATH="$PATH" TMPDIR="$temp" GIT_CONFIG_NOSYSTEM=1 "$@"
}
cm() {
  isolated chezmoi --no-pager "$@"
}
isolated git init -q -b forge/bootstrap "$source_dir"
printf '%s\n' 'local only' > "$HOME/forge/config/host.lua"
printf '%s\n' 'unlisted' > "$source_dir/home/forge/unlisted"
printf '%s\n' 'never deploy' > "$source_dir/home/forge/config/host.lua"
cm init

check_profile() {
  isolated python3 -I - <<'PY'
import json
import os
from pathlib import Path
import re
import stat

home = Path.home()
for rel, mode in {
    ".local": 0o775, ".config": 0o750, ".local/bin": 0o755,
    "forge/agents": 0o700, "forge/agents/AGENTS.md": 0o600,
    "forge/agents/SARA.md": 0o600,
}.items():
    p = home / rel
    info = p.lstat()
    assert not p.is_symlink() and info.st_uid == os.getuid(), rel
    assert stat.S_IMODE(info.st_mode) == mode, rel

for rel, target in {
    ".config/forge": "config",
    ".local/bin/forge": "forge",
    ".local/bin/forge-mux": "forge-mux",
}.items():
    link = home / rel
    dest = home / "forge" / target
    assert link.is_symlink() and os.readlink(link) == str(dest), rel
    assert link.resolve(strict=True) == dest, rel
    assert os.access(link, os.X_OK), rel

lock = json.loads((home / "forge/config/lazy-lock.json").read_text())
assert len(lock) == 38 and {"LazyVim", "lazy.nvim", "sidekick.nvim"} <= lock.keys()
assert all(re.fullmatch("[0-9a-f]{40}", spec["commit"]) for spec in lock.values())
PY
  for name in forge forge-mux links install.sh; do
    test -f "$HOME/forge/$name" && test -x "$HOME/forge/$name" || exit 1
  done
  for name in forge forge-mux env shell.sh links; do
    sh -n "$HOME/forge/$name"
  done
  bash -n "$HOME/forge/install.sh"
  test -s "$HOME/forge/tmux.conf"
  test -s "$HOME/forge/versions.txt"
  test ! -e "$HOME/forge/unlisted"
  isolated git config -f "$HOME/forge/.gitconfig" --get init.defaultBranch | grep -qx main
  cmp "$HOME/forge/agents/AGENTS.md" "$root/home/forge/private_agents/private_AGENTS.md"
  cmp "$HOME/forge/agents/SARA.md" "$root/home/forge/private_agents/private_SARA.md"
  cmp "$HOME/forge/config/lazy-lock.json" "$root/home/forge/config/lazy-lock.json"
  cmp "$HOME/forge/config/lua/plugins/forge.lua" "$root/home/forge/config/lua/plugins/forge.lua"
}

for target in linux-amd64 linux-arm64 darwin-arm64 darwin-amd64; do
  fixture=$(printf '{"chezmoi":{"os":"%s","arch":"%s"}}' "${target%-*}" "${target#*-}")
  cm --override-data "$fixture" status > "$temp/status"
  cm --override-data "$fixture" diff > "$temp/diff"
  cm --override-data "$fixture" apply --dry-run --verbose > "$temp/dry"
  if [ "$target" = linux-amd64 ]; then
    test ! -e "$HOME/forge/forge"
    test ! -L "$HOME/.local/bin/forge"
  fi
  cm --override-data "$fixture" apply --error-on-conflict
  cm --override-data "$fixture" verify
  cm --override-data "$fixture" apply --verbose > "$temp/repeat"
  test ! -s "$temp/repeat"
  check_profile
  grep -Fq "FORGE_PLATFORM=\"$target\"" "$HOME/forge/env"
  test "$(cat "$HOME/forge/config/host.lua")" = 'local only'
  case "$target" in
    linux-*) grep -q fdfind "$HOME/forge/shell.sh" ;;
    darwin-arm64) grep -q /opt/homebrew/bin "$HOME/forge/shell.sh" ;;
    darwin-amd64) grep -q /usr/local/bin "$HOME/forge/shell.sh" ;;
  esac
  echo "$target verified"
done

cm apply --error-on-conflict
isolated "$HOME/forge/links" off
for link in .local/bin/forge .local/bin/forge-mux .config/forge; do
  test ! -L "$HOME/$link"
  test ! -e "$HOME/$link"
done
printf '%s\n' 'keep me' > "$HOME/.local/bin/forge"
if isolated "$HOME/forge/links" 2>"$temp/conflict"; then
  echo 'Occupied launcher path was accepted' >&2
  exit 1
fi
test "$(cat "$HOME/.local/bin/forge")" = 'keep me'
mv "$HOME/.local/bin/forge" "$temp/foreign"
ln -s "$temp/foreign" "$HOME/.local/bin/forge"
if isolated "$HOME/forge/links" 2>"$temp/conflict"; then
  echo 'Foreign launcher link was accepted' >&2
  exit 1
fi
test "$(readlink "$HOME/.local/bin/forge")" = "$temp/foreign"
test "$(cat "$temp/foreign")" = 'keep me'
unlink "$HOME/.local/bin/forge"
isolated "$HOME/forge/links"
check_profile
isolated "$HOME/forge/links" off
cm apply --error-on-conflict
check_profile
cm verify
echo 'Link protection and repair verified'

isolated python3 -I "$root/scripts/portable.py" "$temp/profile.tar.gz"
if isolated python3 -I "$root/scripts/portable.py" "$temp/profile.tar.gz" 2>"$temp/conflict"; then
  echo 'Archive overwrite was accepted' >&2
  exit 1
fi
isolated "$HOME/forge/links" off
mv "$HOME/forge" "$temp/saved"
mkdir "$HOME/forge"
tar -mxzf "$temp/profile.tar.gz" -C "$HOME/forge"
test ! -e "$HOME/forge/config/host.lua"
isolated "$HOME/forge/links"
check_profile
cm verify
isolated "$HOME/forge/links" off
mv "$HOME/forge" "$temp/recovered"
mv "$temp/saved" "$HOME/forge"
isolated "$HOME/forge/links"
check_profile
cm verify
test "$(cat "$HOME/forge/config/host.lua")" = 'local only'
echo 'Archive restore and rollback verified'
