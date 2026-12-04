#!/usr/bin/env python3
import json
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

PACKAGE = Path(__file__).with_name("package.nix")
GITHUB = "https://github.com/imputnet"
ASSETS = {
    "x86_64-linux": ("helium-linux", "helium-{version}-x86_64_linux.tar.xz"),
    "aarch64-linux": ("helium-linux", "helium-{version}-arm64_linux.tar.xz"),
    "aarch64-darwin": ("helium-macos", "helium_{version}_arm64-macos.dmg"),
}

def prefetch_hash(url: str) -> str:
    cmd = ["nix", "store", "prefetch-file", "--json", url]
    return json.loads(subprocess.check_output(cmd, text=True))["hash"]


def replace(text: str, pattern: str, value: str, what: str) -> str:
    text, count = re.subn(pattern, lambda m: m[1] + value, text, count=1)
    if count != 1:
        sys.exit(f"could not find {what} in {PACKAGE.name}")
    return text


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(f"usage: {sys.argv[0]} VERSION")

    version = sys.argv[1].removeprefix("v")
    if not re.fullmatch(r"\d+(\.\d+)+", version):
        sys.exit(f"invalid version: {version}")

    pattern = r'(?m)(^[ \t]*version = ")[^"]+'
    text = replace(PACKAGE.read_text(), pattern, version, "the version")

    urls = {}
    for system, (repo, name) in ASSETS.items():
        asset = name.format(version=version)
        urls[system] = f"{GITHUB}/{repo}/releases/download/{version}/{asset}"

    with ThreadPoolExecutor() as pool:
        hashes = dict(zip(urls, pool.map(prefetch_hash, urls.values())))

    for system, source_hash in hashes.items():
        pattern = rf'({re.escape(system)} = \{{\s*arch = "[^"]+";\s*hash = ")[^"]+'
        text = replace(text, pattern, source_hash, f"the {system} hash")
        print(f"{system}: {source_hash}")

    PACKAGE.write_text(text)
    print(f"updated to {version}")


if __name__ == "__main__":
    main()
