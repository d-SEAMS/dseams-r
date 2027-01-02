#!/bin/sh
# Copyright (c) d-SEAMS developers
# Vendor readcon-core (Rust, cargo) and patched chemfiles 0.10.4 into the
# package tree so `R CMD INSTALL` of the source tarball builds both offline.
#
#   sh tools/vendor-readers.sh SEAMS_CORE_SRC PKG
#
# SEAMS_CORE_SRC is the seams-core tree tools/vendor.sh just copied. The
# readcon-core git pin is subprojects/readcon-core.wrap. The chemfiles
# archive URL and sha256 are scripts/dist_vendor.py and
# cmake/ChemfilesDep.cmake. READCON_SRC, when set, is a readcon-core
# checkout used instead of cloning the wrap revision.
set -eu

root=$1
pkg=$2

if ! command -v python3 >/dev/null 2>&1; then
  echo "vendor-readers.sh: python3 is required to vendor readcon-core and chemfiles" >&2
  exit 1
fi
# Cargo vendor resolves the readcon manifest without compiling the static
# library. The bundled build checks the compiler required by LinkCell.
if ! command -v cargo >/dev/null 2>&1 || ! command -v rustc >/dev/null 2>&1; then
  echo "vendor-readers.sh: rustc >= 1.91.1 and cargo are required to vendor readcon-core" >&2
  exit 1
fi
rustc_ok=$(rustc --version | awk '
  $1 == "rustc" {
    split($2, a, ".")
    split(a[3], p, "-")
    if (a[1] > 1 || (a[1] == 1 && (a[2] > 91 || (a[2] == 91 && p[1] >= 1)))) ok = 1
  }
  END { print ok + 0 }
')
if [ "$rustc_ok" != 1 ]; then
  echo "vendor-readers.sh: rustc >= 1.91.1 is required (found $(rustc --version))" >&2
  exit 1
fi

wrap=$root/subprojects/readcon-core.wrap
if [ ! -f "$wrap" ]; then
  echo "vendor-readers.sh: $wrap is missing" >&2
  exit 1
fi
readcon_url=$(sed -n 's/^url *= *//p' "$wrap")
readcon_rev=$(sed -n 's/^revision *= *//p' "$wrap")
if [ -z "$readcon_url" ] || [ -z "$readcon_rev" ]; then
  echo "vendor-readers.sh: $wrap has no url and revision" >&2
  exit 1
fi

chem_meta=$(python3 - "$root/scripts/dist_vendor.py" "$root/cmake/ChemfilesDep.cmake" << 'PY'
import re
import sys
from pathlib import Path

dist = Path(sys.argv[1]).read_text()
cmake = Path(sys.argv[2]).read_text()
url = re.search(r"https://github.com/chemfiles/chemfiles/archive/refs/tags/[^\" ]+", dist)
digest = re.search(r"URL_HASH SHA256=([0-9a-f]{64})", cmake)
if url is None or digest is None:
    sys.exit("vendor-readers.sh: chemfiles URL or sha256 not found")
if digest.group(1) not in dist:
    sys.exit("vendor-readers.sh: chemfiles sha256 in dist_vendor.py and ChemfilesDep.cmake differ")
print(url.group(0))
print(digest.group(1))
PY
)
chem_url=$(printf '%s\n' "$chem_meta" | sed -n '1p')
chem_sha=$(printf '%s\n' "$chem_meta" | sed -n '2p')

work=${TMPDIR:-/tmp}/dseams-readers-$$
mkdir -p "$work"
cleanup_work() {
  rm -rf "$work"
}
trap cleanup_work EXIT

# readcon-core: library sources plus tools/readcon-Cargo.lock, which pins
# the default dependencies, vendored so cargo build --offline does not
# touch crates.io. inst/AUTHORS and LICENSE.note list that crate set.
readcon_src=${READCON_SRC:-}
if [ -z "$readcon_src" ]; then
  if ! command -v git >/dev/null 2>&1; then
    echo "vendor-readers.sh: git is required to clone readcon-core $readcon_rev" >&2
    exit 1
  fi
  case "${DSEAMS_NO_DOWNLOAD:-}" in
    1|yes|true|TRUE)
      echo "vendor-readers.sh: DSEAMS_NO_DOWNLOAD is set; set READCON_SRC to a readcon-core tree" >&2
      exit 1
      ;;
  esac
  # The wrap names a tag or a commit. git clone --branch takes only a tag.
  git init -q "$work/readcon-core"
  git -C "$work/readcon-core" fetch -q --depth 1 "$readcon_url" "$readcon_rev"
  git -C "$work/readcon-core" checkout -q FETCH_HEAD
  readcon_src=$work/readcon-core
fi
if [ ! -f "$readcon_src/src/lib.rs" ] || [ ! -f "$readcon_src/include/readcon-core.hpp" ]; then
  echo "vendor-readers.sh: $readcon_src is not a readcon-core tree" >&2
  exit 1
fi
# The engine wraps readcon-core 0.19.0 or newer. tools/readcon-Cargo.toml
# replaces this tree's manifest and always records 0.27.4, so the version
# is read here, from the tree's own Cargo.toml. The wrap revision and
# READCON_SRC both reach this check. A pre-release of 0.19.0, such as
# 0.19.0-rc1, is older than that release. A numeric coercion of the whole
# field would accept it, because awk turns "0-rc1" into 0. A trailing
# TOML comment and single quotes are not part of the version. Leaving
# them in the field makes a 0.19.0 release fail the numeric check.
if [ ! -f "$readcon_src/Cargo.toml" ]; then
  echo "vendor-readers.sh: $readcon_src Cargo.toml has no package version" >&2
  exit 1
fi
readcon_ver=$(awk '
  {
    line = $0
    sub(/\r$/, "", line)
  }
  line ~ /^\[package\][[:space:]]*$/ { in_pkg = 1; next }
  in_pkg && line ~ /^\[/ { exit }
  in_pkg && line ~ /^version[[:space:]]*=/ {
    sub(/^version[[:space:]]*=[[:space:]]*/, "", line)
    q = substr(line, 1, 1)
    if (q == "\"" || q == "\047") {
      rest = substr(line, 2)
      end = index(rest, q)
      if (end < 1) {
        exit
      }
      line = substr(rest, 1, end - 1)
    } else {
      sub(/[[:space:]]*#.*$/, "", line)
      sub(/[[:space:]]+$/, "", line)
    }
    print line
    exit
  }
' "$readcon_src/Cargo.toml")
if [ -z "$readcon_ver" ]; then
  echo "vendor-readers.sh: $readcon_src Cargo.toml has no package version" >&2
  exit 1
fi
readcon_ok=$(awk -v have="$readcon_ver" 'BEGIN {
  plus = index(have, "+")
  if (plus > 0) have = substr(have, 1, plus - 1)
  pre = 0
  hyphen = index(have, "-")
  if (hyphen > 0) {
    if (hyphen == length(have)) { print 0; exit }
    have = substr(have, 1, hyphen - 1)
    pre = 1
  }
  if (have !~ /^[0-9]+(\.[0-9]+)*$/) { print 0; exit }
  split(have, A, ".")
  split("0.19.0", B, ".")
  for (i = 1; i <= 3; i++) {
    ai = A[i] + 0
    bi = B[i] + 0
    if (A[i] == "") ai = 0
    if (ai > bi) { print 1; exit }
    if (ai < bi) { print 0; exit }
  }
  if (pre) { print 0; exit }
  print 1
}')
if [ "$readcon_ok" != 1 ]; then
  echo "vendor-readers.sh: readcon-core $readcon_ver is older than 0.19.0" >&2
  exit 1
fi

dest=$pkg/src/readcon-core
rm -rf "$dest"
mkdir -p "$dest"
cp "$pkg/tools/readcon-Cargo.toml" "$dest/Cargo.toml"
cp "$pkg/tools/readcon-Cargo.lock" "$dest/Cargo.lock"
cp "$readcon_src/build.rs" "$readcon_src/LICENSE" "$dest/"
cp -R "$readcon_src/src" "$readcon_src/include" "$dest/"
# build.rs compares this file with the version of the manifest.
sed -n 's/^version = "\(.*\)"$/\1/p' "$dest/Cargo.toml" > "$dest/VERSION"
cat >> "$dest/src/lib.rs" <<'EOF'

// Include the C ABI for the C++ engine in the Rust static library.
extern crate linkcell as _;
extern crate rgsafemath as _;
EOF
# [[nodiscard]] on the C++ wrapper becomes a warning under R CMD check
# when a caller discards the value. The engine copy drops it for the
# same reason.
for f in "$dest"/include/*.h "$dest"/include/*.hpp; do
  sed -e 's/\[\[nodiscard\]\] *//g' \
    -e 's/\[\[deprecated([^]]*)\]\] *//g' \
    -e '/#pragma GCC diagnostic/d' \
    -e '/#pragma clang diagnostic/d' "$f" > "$f.tmp"
  mv "$f.tmp" "$f"
done
(
  cd "$dest"
  cargo vendor --locked vendor >/dev/null
)
if [ ! -f "$dest/vendor/dlpk/.cargo-checksum.json" ]; then
  echo "vendor-readers.sh: cargo vendor did not write readcon-core checksums" >&2
  exit 1
fi
if [ ! -f "$dest/vendor/linkcell/include/linkcell.hpp" ] ||
   [ ! -f "$dest/vendor/linkcell/src/error.cpp" ]; then
  echo "vendor-readers.sh: cargo vendor did not write the LinkCell C++ sources" >&2
  exit 1
fi
# The crates supply the Rust implementations. Their C++ headers live
# in the release archive and share the reader's include directory.
python3 "$pkg/tools/vendor-rgsafemath.py" "$root" "$dest"
# Cargo looks up .cargo-checksum.json. That name is a hidden file, which
# R CMD check notes. The tarball stores the same bytes as
# cargo-checksum.json, and src/Makevars restores the dotted name before
# cargo runs. Other dotted vendor files are not needed to build.
find "$dest/vendor" -name '.cargo-checksum.json' -exec sh -c \
  'mv "$1" "$(dirname "$1")/cargo-checksum.json"' _ {} \;
# Remove Cargo tool configuration and changelog directories from the
# vendored crates. R CMD build omits changelog.d, and Cargo checks
# every file recorded in the manifest during offline installation.
# R CMD check notes a CITATION file outside inst/; the crates'
# CITATION.cff authors are listed in inst/AUTHORS. Zenodo metadata
# describes the crate's deposit and is not a Cargo build input.
find "$dest/vendor" -depth \( \
  -name '.cargo_vcs_info.json' -o -name '.github' -o -name '.ignore' \
  -o -name '.vim' -o -name '.reuse' -o -name '.travis.yml' \
  -o -name '.rustfmt.toml' -o -name '.codecov.yml' -o -name '.gitignore' \
  -o -name '.clippy.toml' -o -name '.tombi.toml' -o -name '.editorconfig' \
  -o -name 'changelog.d' \
  -o -name 'CITATION' -o -name 'CITATION.*' -o -name '.zenodo.json' \
  \) -exec rm -rf {} +
# The manuals and websites of two crates are no part of a build. They bring hidden
# directories and fonts with licences of their own.
rm -rf "$dest/vendor/linkcell/docs" "$dest/vendor/minimage/docs" "$dest/vendor/minimage/website"
# R CMD build hides dotted paths and drops every path under src/ that ends
# in .d (its exclude pattern ^src/.*\.d$). A vendored path of either kind
# left here is missing from the tarball while the checksums still list it.
left=$(find "$dest/vendor" \( -name '.*' -o -name '*.d' \
  -o -name 'CITATION' -o -name 'CITATION.*' \) -print)
if [ -n "$left" ]; then
  printf 'vendor-readers.sh: vendored paths R CMD build or check would reject:\n%s\n' "$left" >&2
  exit 1
fi
python3 - "$dest/vendor" << 'PY'
import json
import sys
from pathlib import Path

root = Path(sys.argv[1])
for checksum in root.rglob("cargo-checksum.json"):
    data = json.loads(checksum.read_text())
    files = data.get("files")
    if not isinstance(files, dict):
        continue
    data["files"] = {
        name: digest
        for name, digest in files.items()
        if (checksum.parent / name).is_file()
    }
    checksum.write_text(json.dumps(data, separators=(",", ":")) + "\n")
PY
{
  echo "readcon-core sources for the bundled CON reader."
  echo "revision: $readcon_rev"
  echo "upstream: $readcon_url"
  echo "Cargo.toml is tools/readcon-Cargo.toml and Cargo.lock is tools/readcon-Cargo.lock."
  echo "Crates are vendored for cargo --offline."
} > "$dest/README"

# chemfiles 0.10.4 with every seams-core patch (mmCIF, MOL2, frame visit,
# LAMMPS Data sections, the VMD molfile readers, hostile-file bounds in
# chemfiles and in its molfiles, TNG, mmtf-cpp and gemmi archives, span
# under NDEBUG, Apple zlib, fmt/libc++), the MinGW flags and msgpack includes
# from tools/chemfiles-molfiles.py, the CMake policy floor from
# tools/chemfiles-cmake-floor.py, and LF line endings in the generated
# headers from tools/chemfiles-lf-headers.py. cmake builds this tree at
# install time.
case "${DSEAMS_NO_DOWNLOAD:-}" in
  1|yes|true|TRUE)
    if [ -z "${CHEMFILES_TARBALL:-}" ]; then
      echo "vendor-readers.sh: DSEAMS_NO_DOWNLOAD is set; set CHEMFILES_TARBALL to chemfiles 0.10.4" >&2
      exit 1
    fi
    ;;
esac
archive=$work/chemfiles.tar.gz
if [ -n "${CHEMFILES_TARBALL:-}" ]; then
  cp "$CHEMFILES_TARBALL" "$archive"
else
  python3 - "$chem_url" "$archive" << 'PY'
import sys
import urllib.request
urllib.request.urlretrieve(sys.argv[1], sys.argv[2])
PY
fi
python3 - "$archive" "$chem_sha" << 'PY'
import hashlib
import sys
got = hashlib.sha256(open(sys.argv[1], "rb").read()).hexdigest()
if got != sys.argv[2]:
    sys.exit("vendor-readers.sh: chemfiles sha256 {} != {}".format(got, sys.argv[2]))
PY
tar -xzf "$archive" -C "$work"
chem_src=$work/chemfiles-0.10.4
if [ ! -d "$chem_src" ]; then
  echo "vendor-readers.sh: chemfiles archive did not contain chemfiles-0.10.4" >&2
  exit 1
fi
# Every patch and script in seams-core's cmake/patches, in the order
# cmake/ChemfilesDep.cmake applies them. The tree is fresh, so each patch
# must apply; external-sources.sh patches the sources inside
# external/DIR.tar.gz and repacks the archive.
patches=$root/cmake/patches
patch_list="mmcif mol2 frame-visit lammpsdata-section molfiles"
sources_list="molfiles:molfile-sources tng:tng-sources mmtf-cpp:mmtf-sources gemmi:gemmi-sources"
for name in $patch_list; do
  patch -p1 -d "$chem_src" -i "$patches/chemfiles-0.10.4-$name.patch"
done
(
  cd "$chem_src"
  for pair in $sources_list; do
    sh "$patches/chemfiles-0.10.4-external-sources.sh" "${pair%%:*}" "${pair#*:}"
  done
)
for name in hostile span-unused; do
  patch -p1 -d "$chem_src" -i "$patches/chemfiles-0.10.4-$name.patch"
done
(
  cd "$chem_src"
  sh "$patches/chemfiles-0.10.4-zlib-apple.sh"
  sh "$patches/chemfiles-0.10.4-fmt-libcxx.sh"
)
# A seams-core pin that adds a patch or script must be applied above
# before it ships.
for f in "$patches"/chemfiles-0.10.4-*; do
  base=$(basename "$f")
  case "$base" in
    chemfiles-0.10.4-external-sources.sh|chemfiles-0.10.4-zlib-apple.sh|\
    chemfiles-0.10.4-fmt-libcxx.sh) continue ;;
  esac
  name=${base#chemfiles-0.10.4-}
  name=${name%.patch}
  case " $patch_list hostile span-unused $sources_list " in
    *" $name "*|*":$name "*) ;;
    *)
      echo "vendor-readers.sh: $base is not applied; add it in ChemfilesDep.cmake order" >&2
      exit 1
      ;;
  esac
done
rm -rf "$pkg/src/chemfiles"
mv "$chem_src" "$pkg/src/chemfiles"
if ! grep -q seams_with_frame "$pkg/src/chemfiles/src/Trajectory.cpp"; then
  echo "vendor-readers.sh: chemfiles frame-visit patch did not apply" >&2
  exit 1
fi
# The MinGW C++ dialect, the type_traits include in the two sources that
# reach msgpack-c, and a check that the molfiles patch builds every plugin
# chemfiles lists as compilable except the ones excluded for a stated
# reason.
python3 "$pkg/tools/chemfiles-molfiles.py" "$pkg/src/chemfiles"
# CMake 4 refuses cmake_minimum_required() below 3.5, which chemfiles and
# the libraries in external/*.tar.gz ask for. Raise each one to
# VERSION 3.5...3.10, then refuse a tree that still has one below.
python3 "$pkg/tools/chemfiles-cmake-floor.py" "$pkg/src/chemfiles"
# configure_file() writes config.h and exports.h through a text-mode
# stream, which is CRLF on Windows, and they are installed under src/.
python3 "$pkg/tools/chemfiles-lf-headers.py" "$pkg/src/chemfiles"
# Tests and diagnostic pragmas are not part of the library the package
# compiles, and R CMD check rejects both the pragmas and the hidden files.
rm -rf "$pkg/src/chemfiles/tests"
find "$pkg/src/chemfiles" -name '*.cpp' -o -name '*.hpp' -o -name '*.h' \
  -o -name '*.c' -o -name '*.cc' | while read -r f; do
  if grep -q '#pragma \(GCC\|clang\) diagnostic' "$f"; then
    sed -e '/#pragma GCC diagnostic/d' -e '/#pragma clang diagnostic/d' \
      "$f" > "$f.tmp"
    mv "$f.tmp" "$f"
  fi
done
find "$pkg/src/chemfiles" -depth \( \
  -name '.codecov.yml' -o -name '.github' -o -name '.gitignore' \
  -o -name '.travis.yml' -o -name '.clang-format' \
  -o -name '*.orig' -o -name '*.rej' \
  \) -exec rm -rf {} +

# CRAN asks that the authors and licences of vendored code be listed.
# Refuse a crate or chemfiles library that inst/AUTHORS or LICENSE.note
# does not name, so a moved pin cannot ship an unlisted part.
python3 - "$dest/vendor" "$pkg/src/chemfiles/external" \
  "$pkg/inst/AUTHORS" "$pkg/LICENSE.note" << 'PY'
import re
import sys
from pathlib import Path

vendor, external = Path(sys.argv[1]), Path(sys.argv[2])
docs = {name: Path(name).read_text(encoding="utf-8") for name in sys.argv[3:]}
wanted = []
for manifest in sorted(vendor.glob("*/Cargo.toml")):
    text = manifest.read_text(encoding="utf-8")
    package = text.split("[package]", 1)[1]
    name = re.search(r'^name = "([^"]+)"', package, re.M).group(1)
    version = re.search(r'^version = "([^"]+)"', package, re.M).group(1)
    wanted.append(name + " " + version)
wanted += sorted(p.name for p in external.glob("*.tar.gz"))
missing = [
    "{} lacks {}".format(Path(doc).name, entry)
    for doc, text in docs.items()
    for entry in wanted
    if not re.search(r"^" + re.escape(entry) + r"\b", text, re.M)
]
if missing:
    sys.exit("vendor-readers.sh: " + "; ".join(missing))
PY

extdata=$pkg/inst/extdata
mkdir -p "$extdata"
con=$root/input/eon/tiny_multi_cuh2.con
if [ ! -f "$con" ]; then
  echo "vendor-readers.sh: $con is missing; the CON example is part of the package" >&2
  exit 1
fi
cp "$con" "$extdata/tiny_multi_cuh2.con"
cp "$pkg/tools/readers/tiny.pdb" "$pkg/tools/readers/tiny.gro" \
  "$pkg/tools/readers/tiny.xyz" "$pkg/tools/readers/tiny.pqr" \
  "$pkg/tools/readers/tiny.xsf" "$pkg/tools/readers/tiny.cube" \
  "$pkg/tools/readers/tiny.rst7" "$pkg/tools/readers/tiny.mae" \
  "$pkg/tools/readers/tiny.mmtf" "$extdata/"

echo "vendor-readers.sh: readcon-core $readcon_rev and chemfiles 0.10.4"
