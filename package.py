"""Check CurseForge's export against the TOC, then build a local install ZIP."""
from hashlib import sha256
from pathlib import Path, PurePosixPath
import re
import struct
import subprocess
import sys
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

root = Path(__file__).resolve().parent
sys.path.insert(0, str(root / ".luaenv"))
import yaml

addon = "PvPAltTracker"
toc = root / f"{addon}.toc"
version = (root / "VERSION").read_text(encoding="utf-8").strip()
assert re.fullmatch(r"[0-9]+[.][0-9]+[.][0-9]+(?:-(?:alpha|beta)[.0-9]*)?", version)
source = toc.read_text(encoding="utf-8")
assert source.count("@project-version@") == 1
lines = source.splitlines()
assert "## Interface: 120107" in lines
assert "## SavedVariables: PvPAltTrackerDB" in lines
assert "## Version: @project-version@" in lines
files = [line.strip().replace("\\", "/") for line in lines if line.strip() and not line.startswith("#")]
assert files and len(set(files)) == len(files)
assert all(re.fullmatch(r"src/[a-zA-Z]+\.lua", f) for f in files)
assert set(files) == {f.relative_to(root).as_posix() for f in (root / "src").rglob("*.lua")}
assert files[-1] == "src/Core.lua"
logo = "Media/Logo.tga"

# CurseForge checks out the repository, skips dot paths and honours exact
# ignore paths. Check untracked source too, so this works before the first commit.
assert not (root / "pkgmeta.yaml").exists(), "pkgmeta.yaml would supersede .pkgmeta"
meta = yaml.safe_load((root / ".pkgmeta").read_text(encoding="utf-8"))
assert meta["package-as"] == addon and meta["enable-nolib-creation"] is False
assert set(meta) == {"package-as", "enable-nolib-creation", "manual-changelog", "ignore"}
changelog = "CHANGELOG.md"
assert meta["manual-changelog"] == {"filename": changelog, "markup-type": "markdown"}
notes = (root / changelog).read_text(encoding="utf-8")
assert notes.strip(), "CurseForge release notes are empty"
latest = re.search(r"^##\s+(\S+)", notes, re.MULTILINE)
if not latest or latest[1] != version:
    print(f"Warning: {changelog} does not start with release {version}", file=sys.stderr)
packaged = [toc.name, *files, logo, changelog]
ignore = set(meta["ignore"])
if (root / ".git").exists():
    paths = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=root
    ).decode("utf-8").strip("\0").split("\0")
    assert ".pkgmeta" in paths, "Git cannot see .pkgmeta"
else:
    # A source archive has no index. Skip local build products in that case.
    paths = [p.relative_to(root).as_posix() for p in root.rglob("*")
             if p.is_file() and p.suffix.lower() != ".zip"]

def included(path):
    p = PurePosixPath(path)
    if any(part.startswith(".") for part in p.parts):
        return False
    return path not in ignore and not any(parent.as_posix() in ignore for parent in p.parents)

export = {path for path in paths if included(path)}
expected = set(packaged)
assert export == expected, f"CurseForge layout mismatch. Extra {export - expected}, missing {expected - export}"
print(f"CurseForge layout OK: {addon}/{toc.name}, {len(files)} modules, {logo} and {changelog}")

# The hosted packager replaces the token with the pushed tag. VERSION supplies
# the corresponding value for local builds without requiring tags or network.
content = {f"{addon}/{f}": (root / f).read_bytes() for f in packaged}
key = f"{addon}/{toc.name}"
content[key] = content[key].replace(b"@project-version@", version.encode("ascii"))
for name, body in content.items():
    if name == f"{addon}/{logo}":
        # Uncompressed 32-bit true-colour TGA, no colour map or image ID.
        assert len(body) >= 18 and body[:3] == b"\x00\x00\x02", f"Invalid TGA header in {name}"
        width, height, depth, flags = struct.unpack_from("<HHBB", body, 12)
        assert depth == 32 and flags in (0x08, 0x28), f"Expected BGRA with 8-bit alpha in {name}"
        assert all(n > 0 and (n & (n - 1)) == 0 for n in (width, height)), f"Expected power-of-two dimensions in {name}"
        assert len(body) == 18 + width * height * 4, f"Invalid TGA pixel data length in {name}"
    else:
        assert body and "\x00" not in body.decode("utf-8") and b"@project-version@" not in body
target = root / f"{addon}-{version}.zip"
with ZipFile(target, "w") as archive:
    for name, body in content.items():
        info = ZipInfo(name, (2026, 12, 23, 0, 0, 0))
        info.create_system = 3
        info.external_attr = 0o100644 << 16
        archive.writestr(info, body, compress_type=ZIP_DEFLATED)
with ZipFile(target) as archive:
    assert archive.testzip() is None
    assert archive.namelist() == list(content)
    assert all(archive.read(name) == content[name] for name in content)
print(f"Verified {target.name}: {len(files)} Lua modules + TOC + logo + changelog, one folder, {target.stat().st_size:,} bytes")
print("SHA-256", sha256(target.read_bytes()).hexdigest())
