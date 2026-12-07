"""Validate the TOC and package the installable add-on from its allowlisted files."""
from argparse import ArgumentParser
from pathlib import Path
import re
from tempfile import NamedTemporaryFile
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parent.parent
ADDON = "NoRushFlow"
TOC = f"{ADDON}.toc"
# The bundled font and its licence; named one by one so local fonts never ship.
FONT_FILES = (
    Path("Shared/Media/Inter-SemiBold.ttf"), Path("Shared/Media/OFL-Inter.txt"),
    Path("Retail/Media/FiraSansCondensed-Medium.ttf"), Path("Retail/Media/OFL-FiraSansCondensed.txt"),
)


def manifest():
    metadata = {}
    files = []
    for line in (ROOT / TOC).read_text().splitlines():
        if line.startswith("##"):
            key, value = line[2:].split(":", maxsplit=1)
            key = key.strip()
            if key in metadata:
                raise ValueError(f"Duplicate TOC field: {key}")
            metadata[key] = value.strip()
        elif line and not line.startswith("#"):
            files.append(Path(line.replace("\\", "/")))
    if not re.fullmatch(r"\d+\.\d+\.\d+(-beta\.\d+)?", metadata["Version"]):
        raise ValueError("Invalid TOC version")
    interfaces = [part.strip() for part in metadata["Interface"].split(",")]
    if (len(interfaces) < 2
            or not all(re.fullmatch(r"\d{6}", i) for i in interfaces[:-1])
            or not re.fullmatch(r"1[6-9]\d{3}", interfaces[-1])
            or len(set(interfaces)) != len(interfaces)):
        raise ValueError("At least one Retail and exactly one Forever interface (last) are required")
    paths = set(files)
    # The pure boot modules load first; Bootstrap.lua follows right after them.
    boot = [path for path in files if path.parts[:2] == ("Shared", "Boot")]
    if (len(paths) != len(files) or not files or files[:len(boot)] != boot
            or files[len(boot)] != Path("Bootstrap.lua")):
        raise ValueError("Invalid TOC order or duplicate sources")
    for directory in ("Retail", "Forever", "Shared"):
        expected = {path.relative_to(ROOT) for path in (ROOT / directory).rglob("*.lua")}
        if {path for path in paths if path.parts[0] == directory} != expected:
            raise ValueError(f"TOC and runtime sources differ in {directory}")
    for path in files:
        if path.is_absolute() or ".." in path.parts or not (ROOT / path).is_file():
            raise ValueError(f"Invalid runtime file: {path}")
    for directory in ("Retail", "Forever", "Shared"):
        for path in (ROOT / directory).glob("Media/**/*"):
            if path.is_file() and path.suffix.lower() in {".tga", ".png", ".blp"}:
                paths.add(path.relative_to(ROOT))
    for path in FONT_FILES:
        if not (ROOT / path).is_file():
            raise ValueError(f"Missing bundled font file: {path}")
        paths.add(path)
    return metadata["Version"], sorted(paths | {Path(TOC), Path("Bindings.xml")})


def package(output, version, files):
    output.mkdir(parents=True, exist_ok=True)
    path = output / f"{ADDON}-{version}.zip"
    with NamedTemporaryFile(dir=output, suffix=".zip", delete=False) as temporary:
        staged = Path(temporary.name)
    try:
        with ZipFile(staged, "w", compression=ZIP_DEFLATED) as archive:
            for file in files:
                archive.write(ROOT / file, f"{ADDON}/{file.as_posix()}")
        with ZipFile(staged) as archive:
            assert archive.testzip() is None
            assert archive.namelist() == [f"{ADDON}/{file.as_posix()}" for file in files]
            for file in files:
                assert archive.read(f"{ADDON}/{file.as_posix()}") == (ROOT / file).read_bytes()
        staged.chmod(0o644)
        staged.replace(path)
    finally:
        staged.unlink(missing_ok=True)
    print(path.resolve())


def main():
    parser = ArgumentParser()
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--check", action="store_true")
    mode.add_argument("--output-dir", type=Path)
    args = parser.parse_args()
    version, files = manifest()
    if args.check:
        print(f"TOC and package manifest OK ({len(files)} files, version {version})")
    else:
        package(args.output_dir, version, files)


if __name__ == "__main__":
    main()
