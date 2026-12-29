"""Create a same-platform Forge recovery archive from verified managed targets."""
import argparse
from hashlib import sha256
import os
from pathlib import Path
import subprocess
import tarfile
from tempfile import TemporaryDirectory


def main():
    root = Path.home() / "forge"
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, nargs="?", default=root / "portable.tar.gz")
    dest = parser.parse_args().output.absolute()
    if dest.exists() or dest.is_symlink():
        raise SystemExit("Choose a new archive path")
    subprocess.run(["chezmoi", "verify"], check=True)
    names = subprocess.check_output(
        ["chezmoi", "managed", "--include=files,symlinks", str(root)], text=True
    ).splitlines()
    if "forge/config/lazy-lock.json" not in names or "forge/install.sh" not in names:
        raise SystemExit("Expected a managed Forge profile")
    with TemporaryDirectory(dir=dest.parent) as tmp:
        archive = Path(tmp) / "portable.tar.gz"
        expected = {}
        with tarfile.open(archive, "w:gz", dereference=False) as out:
            for name in names:
                relative = Path(name).relative_to("forge")
                path = root / relative
                if ".." in relative.parts or path.parent.resolve() != path.parent:
                    raise SystemExit("Unexpected path or parent link")
                info = out.gettarinfo(str(path), str(relative))
                info.uid = info.gid = 0
                info.uname = info.gname = ""
                if info.issym():
                    expected[info.name] = os.readlink(path)
                    out.addfile(info)
                elif info.isfile():
                    expected[info.name] = sha256(path.read_bytes()).digest()
                    with path.open("rb") as f:
                        out.addfile(info, f)
                else:
                    raise SystemExit("Unexpected file type")
        with tarfile.open(archive) as check:
            actual = {i.name: i.linkname if i.issym() else sha256(check.extractfile(i).read()).digest()
                      for i in check}
        if actual != expected:
            raise SystemExit("Archive verification failed")
        archive.chmod(0o600)
        os.link(archive, dest)
    print(f"{len(expected)} entries verified, SHA-256 {sha256(dest.read_bytes()).hexdigest()}")


if __name__ == "__main__":
    main()
