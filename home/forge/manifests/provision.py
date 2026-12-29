"""Provision missing tools and locked plugins. Refuse to replace existing trees."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import gzip
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

root = Path.home() / "forge"
deps = root / "manifests"
tools = root / "tools"
plugins = Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share") / "forge/lazy"


def check(ok, message):
    if not ok:
        raise SystemExit(message)


def run(*args, **kwargs):
    subprocess.run(args, check=True, **kwargs)


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def provision(dest, stamp, build):
    marker = dest / ".forge-version"
    if dest.exists() or dest.is_symlink():
        check(not dest.is_symlink() and marker.is_file() and marker.read_text() == stamp,
              f"Review existing {dest} and move it aside before upgrading")
        return
    with TemporaryDirectory(dir=dest.parent) as tmp:
        tree = Path(tmp) / "new"
        tree.mkdir()
        build(tree)
        (tree / ".forge-version").write_text(stamp)
        tree.rename(dest)


def release(tree, url, digest):
    archive = tree.parent / "release.tar.gz"
    run("curl", "-fsSL", "--proto", "=https", "--proto-redir", "=https",
        "--output", archive, url)
    check("sha256:" + sha256(archive.read_bytes()).hexdigest() == digest, "Digest mismatch")
    if "/tree-sitter/" in url:
        binary = tree / "tree-sitter"
        with gzip.open(archive, "rb") as src, binary.open("xb") as out:
            shutil.copyfileobj(src, out)
        binary.chmod(0o700)
    else:
        run("tar", "-xf", archive, "--strip-components=1", "-C", tree)


def debugger():
    # venv scripts contain absolute paths. Build in place only on a fresh target.
    dest = root / "py"
    check(not dest.is_symlink(), f"Review {dest}")
    if not dest.exists():
        run(sys.executable, "-I", "-m", "venv", dest)
        run(dest / "bin/python", "-I", "-m", "pip", "--isolated", "install",
            "--disable-pip-version-check", "--no-cache-dir", "--require-hashes",
            "--no-deps", "--only-binary=:all:", "-r", deps / "debugpy.txt")
    check(output(dest / "bin/python", "-I", "-c", "import debugpy; print(debugpy.__version__)")
          == "1.8.23", "Review existing debugpy environment")


def node_tools(tree):
    for file in ("package.json", "package-lock.json"):
        shutil.copyfile(deps / file, tree / file)
    run(root / "node/bin/npm", "ci", "--cache", tools / "npm-cache", "--ignore-scripts", "--no-audit", "--no-fund", "--omit=optional", cwd=tree)


def plugin(item):
    name, url = item
    commit = lock[name]["commit"]
    check(re.fullmatch(r"[A-Za-z0-9_.-]+", name) and name not in (".", "..")
          and re.fullmatch(r"git@github.com:[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+\.git", url)
          and re.fullmatch(r"[0-9a-f]{40}", commit), "Invalid plugin entry")
    dest = plugins / name
    if not dest.exists() and not dest.is_symlink():
        with TemporaryDirectory(dir=plugins) as tmp:
            tree = Path(tmp) / "repo"
            run("git", "clone", "-q", "--filter=blob:none", "--no-checkout", url, tree)
            run("git", "-C", tree, "checkout", "-q", "--detach", commit)
            tree.rename(dest)
    check(not dest.is_symlink() and (dest / ".git").is_dir()
          and output("git", "-C", dest, "remote", "get-url", "origin") == url
          and output("git", "-C", dest, "rev-parse", "HEAD") == commit
          and not output("git", "-C", dest, "status", "--porcelain"),
          f"Review local changes or version mismatch in {dest}")


if __name__ == "__main__":
    check(sys.version_info >= (3, 9), "Python 3.9+ required")
    machine = {"aarch64": "arm64", "x86_64": "amd64"}.get(platform.machine(), platform.machine())
    target = f"{sys.platform}-{machine}"
    check(target == os.environ["FORGE_PLATFORM"], "Render the profile on the target host")
    assets = [s.split() for s in (deps / "releases.txt").read_text().splitlines()]
    selected = [(digest, url) for os_id, digest, url in assets if os_id == target]
    check(len(selected) == 4, f"No release set for {target}")
    for command in ("curl", "tar", "git", "tmux", "lazygit", "rg", "fzf"):
        check(shutil.which(command), f"Missing prerequisite: {command}")
    lock = json.loads((root / "config/lazy-lock.json").read_text())
    urls = dict(s.split() for s in (deps / "plugins.txt").read_text().splitlines())
    check(urls.keys() == lock.keys(), "Check plugin URLs against the lockfile")
    for directory in (tools, plugins.parent, plugins):
        check(not directory.is_symlink(), f"Review symlink {directory}")
        directory.mkdir(exist_ok=True, parents=True)
    for digest, url in selected:
        if "/neovim/" in url:
            dest = root / os.environ["FORGE_NVIM"]
            check(url.endswith("/" + dest.name + ".tar.gz") and dest.parent == root, "Wrong Neovim build")
        elif "/tree-sitter/" in url:
            dest = tools / "tree-sitter"
        elif "/astral-sh/ruff/" in url:
            dest = tools / "ruff"
        elif url.startswith("https://nodejs.org/dist/"):
            dest = root / "node"
        else:
            raise SystemExit("Unknown tool release")
        provision(dest, digest, lambda tree: release(tree, url, digest))
    debugger()
    provision(tools / "languages", sha256((deps / "package-lock.json").read_bytes()).hexdigest(), node_tools)
    with ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(plugin, urls.items()))
    for cmd in ("nvim", "ruff", "pyright", "tmux", "lazygit", "git", "node", "tree-sitter"):
        print(output(cmd, "-V" if cmd == "tmux" else "--version").splitlines()[0])
    print(f"{len(lock)} plugin checkouts verified")
