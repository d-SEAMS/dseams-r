#!/bin/sh
# Tools a bundled build needs. configure and configure.win source this
# file. The functions set CARGO, CMAKE and OBJCOPY in the caller, and
# they refuse a rustc, cmake or objcopy the build cannot use.
# tools/reader-symbols.sh runs its objcopy through run_objcopy, and
# tools/check-reader-symbols.sh tests the objcopy configure would take.

find_tool() {
  for _bt_tool in "$@"; do
    if command -v "${_bt_tool}" >/dev/null 2>&1; then
      command -v "${_bt_tool}"
      return 0
    fi
  done
  return 0
}

# Print the path of LLVM's objcopy on macOS, or nothing. GNU objcopy does
# not rewrite Mach-O archives. The first of these is taken:
# 1. llvm-objcopy on PATH.
# 2. Homebrew's. Its llvm is keg-only, so this copy is often not on PATH.
#    brew names the keg; the two default prefixes (Apple silicon, then
#    Intel) serve when brew is not on PATH.
# 3. rust-objcopy, the copy rustc strips Mach-O files with. It is part of
#    the rustc component and sits beside rust-lld, outside PATH.
darwin_objcopy() {
  _bt_found=$(find_tool llvm-objcopy)
  if [ -n "${_bt_found}" ]; then
    printf '%s\n' "${_bt_found}"
    return 0
  fi
  set -- /opt/homebrew/opt/llvm/bin/llvm-objcopy /usr/local/opt/llvm/bin/llvm-objcopy
  if command -v brew >/dev/null 2>&1 \
    && _bt_prefix=$(brew --prefix llvm 2>/dev/null); then
    set -- "${_bt_prefix}/bin/llvm-objcopy" "$@"
  fi
  if command -v rustc >/dev/null 2>&1 \
    && _bt_prefix=$(rustc --print sysroot 2>/dev/null); then
    _bt_host=$(rustc -vV 2>/dev/null | sed -n 's/^host: //p')
    set -- "$@" "${_bt_prefix}/lib/rustlib/${_bt_host}/bin/rust-objcopy"
  fi
  for _bt_found in "$@"; do
    if [ -x "${_bt_found}" ]; then
      printf '%s\n' "${_bt_found}"
      return 0
    fi
  done
  return 0
}

# Run an objcopy with its arguments. The rust-objcopy that rustc 1.98 to
# 1.100 ship for Apple silicon needs libLLVM.dylib from the lib directory
# of its toolchain and does not look there by itself
# (https://github.com/rust-lang/rust/issues/164063). rustup names that
# directory in DYLD_FALLBACK_LIBRARY_PATH for rustc; this does the same
# for a direct call.
run_objcopy() {
  case "$1" in
    */lib/rustlib/*/bin/rust-objcopy)
      DYLD_FALLBACK_LIBRARY_PATH="${1%/rustlib/*}" "$@"
      ;;
    *)
      "$@"
      ;;
  esac
}

# True when the program is LLVM's objcopy and starts. A program named
# llvm-objcopy can be a wrapper around another objcopy. Only LLVM's
# rewrites Mach-O symbol names, and its --version says LLVM.
objcopy_is_llvm() {
  run_objcopy "$1" --version 2>/dev/null | sed -n 1p | grep -i -q llvm
}

discover_reader_tools() {
  CARGO=$(find_tool cargo)
  CMAKE=$(find_tool cmake)
  if [ "$(uname -s)" = Darwin ]; then
    OBJCOPY=$(darwin_objcopy)
  else
    OBJCOPY=$(find_tool objcopy llvm-objcopy)
  fi
}

require_reader_tools() {
  _bt_label=$1
  if [ -z "${CARGO}" ] || [ -z "${CMAKE}" ] || ! command -v rustc >/dev/null 2>&1; then
    printf '%s\n' "${_bt_label}: the bundled build needs rustc >= 1.91.1, cargo, and cmake >= 3.15 on PATH" >&2
    exit 1
  fi
  # cmake --install, which the chemfiles rule runs, is new in 3.15.
  _bt_cmake_ok=$("${CMAKE}" --version | awk '
    $1 == "cmake" && $2 == "version" {
      split($3, a, ".")
      if (a[1] > 3 || (a[1] == 3 && a[2] >= 15)) ok = 1
    }
    END { print ok + 0 }
  ')
  if [ "${_bt_cmake_ok}" != 1 ]; then
    printf '%s\n' "${_bt_label}: cmake >= 3.15 is required to build chemfiles (found $("${CMAKE}" --version | sed -n 1p))" >&2
    exit 1
  fi
  _bt_rustc_ok=$(rustc --version | awk '
    $1 == "rustc" {
      split($2, a, ".")
      split(a[3], p, "-")
      if (a[1] > 1 || (a[1] == 1 && (a[2] > 91 || (a[2] == 91 && p[1] >= 1)))) ok = 1
    }
    END { print ok + 0 }
  ')
  if [ "${_bt_rustc_ok}" != 1 ]; then
    printf '%s\n' "${_bt_label}: rustc >= 1.91.1 is required to build readcon-core (found $(rustc --version))" >&2
    exit 1
  fi
  if [ -z "${OBJCOPY}" ]; then
    printf '%s\n' "${_bt_label}: objcopy (GNU binutils) or llvm-objcopy is needed to build the bundled readers; on macOS it is LLVM's, from PATH, from Homebrew llvm, or the rust-objcopy of a rustup toolchain" >&2
    exit 1
  fi
  if [ "$(uname -s)" = Darwin ] && ! objcopy_is_llvm "${OBJCOPY}"; then
    printf '%s\n' "${_bt_label}: on macOS the bundled readers need LLVM's llvm-objcopy; ${OBJCOPY} --version does not report LLVM:" >&2
    run_objcopy "${OBJCOPY}" --version >&2 || :
    exit 1
  fi
}

# Print the directory in which a compiler, given with its arguments, finds
# sqlite3.h without an -I flag, or nothing.
sqlite_header_dir() {
  printf '%s\n' '#include <sqlite3.h>' \
    | "$@" -E -x c - 2>/dev/null \
    | sed -n 's|^#[^"]*"\(.*\)/sqlite3\.h".*|\1|p' \
    | sed -n 1p
}

# chemfiles' dmsplugin needs SQLite3. Set SQLITE_LIBS to the link flags and
# CHEMFILES_CMAKE_ARGS to what cmake needs to find the library. The
# arguments are the name of the calling script and the C compiler with its
# own arguments.
#
# A pkg-config module gives the prefix. On macOS every SDK has SQLite3, and
# Homebrew's module for it names the SDK of the Command Line Tools as the
# prefix, but no include directory. The compiler may use another SDK, such
# as Xcode's, and the C headers of a second SDK on its command line hide
# those of libc++. In that case, and without a module, cmake gets the
# directory in which the compiler itself finds the header; cmake adds no
# flag for a directory the compiler searches anyway.
# shellcheck disable=SC2034 # configure reads both variables
find_sqlite() {
  _bt_label=$1
  shift
  PKG_CONFIG=${PKG_CONFIG:-pkg-config}
  SQLITE_LIBS="-lsqlite3"
  CHEMFILES_CMAKE_ARGS=""
  _bt_system=$(uname -s)
  if command -v "${PKG_CONFIG}" >/dev/null 2>&1 \
    && "${PKG_CONFIG}" --exists sqlite3; then
    if [ "${_bt_system}" != Darwin ] \
      || [ -n "$("${PKG_CONFIG}" --cflags-only-I sqlite3)" ]; then
      _bt_prefix=$("${PKG_CONFIG}" --variable=prefix sqlite3)
      SQLITE_LIBS=$("${PKG_CONFIG}" --libs sqlite3)
      CHEMFILES_CMAKE_ARGS="-DCMAKE_PREFIX_PATH=${_bt_prefix}"
      # Emscripten's toolchain file keeps cmake inside its own sysroot, so
      # the library is named outright.
      if [ "${_bt_system}" = Emscripten ]; then
        CHEMFILES_CMAKE_ARGS="'-DSQLite3_INCLUDE_DIR=${_bt_prefix}/include' '-DSQLite3_LIBRARY=${_bt_prefix}/lib/libsqlite3.a'"
      fi
      echo "${_bt_label}: SQLite3 $("${PKG_CONFIG}" --modversion sqlite3) under ${_bt_prefix}"
      return 0
    fi
  fi
  if [ "${_bt_system}" = Darwin ]; then
    _bt_include=$(sqlite_header_dir "$@")
    if [ -n "${_bt_include}" ]; then
      CHEMFILES_CMAKE_ARGS="'-DSQLite3_INCLUDE_DIR=${_bt_include}' '-DSQLite3_LIBRARY=${_bt_include%/include}/lib/libsqlite3.tbd'"
      echo "${_bt_label}: SQLite3 on the compiler's default path, in ${_bt_include}"
      return 0
    fi
  fi
  echo "${_bt_label}: no sqlite3 pkg-config module; CMake looks for SQLite3 in its default paths"
}

# Makevars.win bakes SEAMS_LANG_VERSION. Unix configure substitutes the
# version from DESCRIPTION instead, so a stale Windows file would build
# the wrong string. vendor.sh and configure.win both call this.
require_makevars_win_version() {
  _bt_root=$1
  _bt_version=$2
  _bt_label=$3
  _bt_mk=${_bt_root}/src/Makevars.win
  if [ ! -f "${_bt_mk}" ] || ! grep -q "SEAMS_LANG_VERSION='\"${_bt_version}\"'" "${_bt_mk}"; then
    printf '%s\n' "${_bt_label}: src/Makevars.win does not carry version ${_bt_version}" >&2
    return 1
  fi
  return 0
}

# basename safe to assign in a makefile. The directory may contain
# spaces; the name itself may not, and it may not introduce make syntax.
make_tool_name() {
  _bt_tool=$1
  _bt_label=$2
  _bt_base=$(basename "${_bt_tool}")
  case "${_bt_base}" in
    *[!A-Za-z0-9._-]*)
      printf '%s\n' "${_bt_label}: the tool name ${_bt_base} cannot be written into a makefile" >&2
      return 1
      ;;
  esac
  printf '%s\n' "${_bt_base}"
}
