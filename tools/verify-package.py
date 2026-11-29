"""Compare a built ZIP with the files NoRushFlow needs at runtime (TOC, media, font)."""
from sys import argv
from zipfile import ZipFile

from package import ADDON, manifest


def main():
    if len(argv) != 2:
        raise SystemExit("usage: verify-package.py ZIP")
    _, files = manifest()
    expected = {f"{ADDON}/{path.as_posix()}" for path in files}
    with ZipFile(argv[1]) as archive:
        actual = {name for name in archive.namelist() if not name.endswith("/")}
    if actual != expected:
        for label, names in (("missing", expected - actual), ("unexpected", actual - expected)):
            for name in sorted(names):
                print(f"{label}: {name}")
        raise SystemExit("package contents differ from the manifest")
    print(f"package contents OK ({len(actual)} files)")


if __name__ == "__main__":
    main()
