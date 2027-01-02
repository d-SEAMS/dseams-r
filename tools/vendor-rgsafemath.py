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

# The crates carry VERSION. The headers come from REVISION, the commit that
# the seams-core wrap names.
VERSION = "0.28.1"
REVISION = "926a1abea36df83446d2b162b9cf78dd900c5253"
HEADERS = {
    "rgsafemath.h": "0f6df0ad80ccc77d8776f8285c102af09804b753e02bd388d8981d92266c6ffd",
    "rgsafemath.hpp": "f2dc4e05cb27f29e56c6a82c05b804a1ccd297fefcd7ad389004133d67040958",
    "rgsafemath_exact.hpp": "c6f3a2cd99455d3691cdfa80ed405ffd99e039c69a877c7eb3db161d2833ba02",
    "rgsafemath_geometry.hpp": "4887c68458bbabf9bfc28eebb87b2a63c683725f77c567561f2e96f21aa87e2b",
    "rgsafemath_lanes.hpp": "80bd79a094ca02c97c9023615ed8d90026c87f4c4ee1f9435f45800c65a167d5",
    "rgsafemath_lanes_body.hpp": "bf79d0f135d3c5ba5aeb57d9e3a7f34d0b35759d4c940fdb901bd07d07135f63",
    "rgsafemath_lanes_each.hpp": "3abc3bc705706a306d040245e98c1912eab5e38130d3c12e8a652708f21d9e3a",
    "rgsafemath_log.hpp": "80e6c3f79f1b410bbb56f99f0ca9a56e41c08861c7ec3fe492cd7f1523f98338",
    "rgsafemath_scalar.hpp": "eeabff4dfa34483e99513762677121e4c59251b70206b7afec6da28a4f90b62d",
    "rgsafemath_version.h": "95b5f9e22b6c06c6be87c9fd6168de1cc8a54d2b056807535ff55dd9b2541e5d",
}


def read_headers(engine):
    source = os.environ.get("RGSAFEMATH_SRC")
    tree = Path(source) if source else engine / "subprojects" / "rgsafemath"
    if source or (tree / "include/rgsafemath.h").is_file():
        return {name: (tree / "include" / name).read_bytes() for name in HEADERS}
    if os.environ.get("DSEAMS_NO_DOWNLOAD", "").lower() in ("1", "true", "yes"):
        sys.exit("Set RGSAFEMATH_SRC to the rgsafemath " + REVISION + " tree")
    url = "https://codeload.github.com/OmniPotentRPC/rgsafemath/tar.gz/" + REVISION
    with urllib.request.urlopen(url, timeout=120) as reply:
        data = reply.read()
    prefix = f"rgsafemath-{REVISION}/include/"
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as archive:
        return {name: archive.extractfile(prefix + name).read() for name in HEADERS}


def main(engine, dest):
    lock = (dest / "Cargo.lock").read_text(encoding="utf-8")
    for name in ("rgsafemath-core", "rgsafemath-capi"):
        if f'name = "{name}"\nversion = "{VERSION}"' not in lock:
            sys.exit(f"{name} does not match headers {VERSION}")
    wrap = (engine / "subprojects/rgsafemath.wrap").read_text(encoding="utf-8")
    if not re.search(r"^revision\s*=\s*" + REVISION + r"\s*$", wrap, re.M):
        sys.exit("seams-core and the bundled rgsafemath revisions differ")
    headers = read_headers(engine)
    for name, data in headers.items():
        if hashlib.sha256(data).hexdigest() != HEADERS[name]:
            sys.exit("Incorrect SHA-256 for " + name)
    for name, data in headers.items():
        (dest / "include" / name).write_bytes(data)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
