#!/usr/bin/env python3
# Copyright (c) d-SEAMS developers
# SPDX-License-Identifier: MIT
"""Copy the public headers corresponding to the two locked Rust crates."""

import hashlib
import io
import os
from pathlib import Path
import re
import sys
import tarfile
import urllib.request

VERSION = "0.9.0"
HEADERS = {
    "rgsafemath.h": "c35f5a1f578bb9ccded815638ee24b62416e0b2f3222d83c5af98a1d81223c30",
    "rgsafemath.hpp": "ecc7c56c3831e6dc5f1fbbc4fc9e663fa31e56511060ce51e4056f45b157d0c6",
    "rgsafemath_version.h": "6d56421113be75003f78a4f13c3762601203d45500ae37ae1cf99a867c5dee7c",
}


def read_headers(engine):
    source = os.environ.get("RGSAFEMATH_SRC")
    tree = Path(source) if source else engine / "subprojects" / "rgsafemath"
    if source or (tree / "include/rgsafemath.h").is_file():
        return {name: (tree / "include" / name).read_bytes() for name in HEADERS}
    if os.environ.get("DSEAMS_NO_DOWNLOAD", "").lower() in ("1", "true", "yes"):
        sys.exit("Set RGSAFEMATH_SRC to the rgsafemath v" + VERSION + " tree")
    url = "https://codeload.github.com/OmniPotentRPC/rgsafemath/tar.gz/refs/tags/v" + VERSION
    with urllib.request.urlopen(url, timeout=120) as reply:
        data = reply.read()
    prefix = f"rgsafemath-{VERSION}/include/"
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as archive:
        return {name: archive.extractfile(prefix + name).read() for name in HEADERS}


def main(engine, dest):
    lock = (dest / "Cargo.lock").read_text(encoding="utf-8")
    for name in ("rgsafemath-core", "rgsafemath-capi"):
        if f'name = "{name}"\nversion = "{VERSION}"' not in lock:
            sys.exit(f"{name} does not match headers {VERSION}")
    wrap = (engine / "subprojects/rgsafemath.wrap").read_text(encoding="utf-8")
    if not re.search(r"^revision\s*=\s*v" + re.escape(VERSION) + r"\s*$", wrap, re.M):
        sys.exit("seams-core and the bundled rgsafemath versions differ")
    headers = read_headers(engine)
    for name, data in headers.items():
        if hashlib.sha256(data).hexdigest() != HEADERS[name]:
            sys.exit("Incorrect SHA-256 for " + name)
    for name, data in headers.items():
        (dest / "include" / name).write_bytes(data)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
