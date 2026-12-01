# Copyright (c) d-SEAMS developers

# configure and configure.win obtain chemfiles and readcon-core through
# tools/ensure-vendored.sh, which runs tools/vendor.sh, which runs
# tools/vendor-readers.sh. That script is the detection path: READCON_SRC
# when it is set, otherwise the wrap revision. The manifest it installs is
# tools/readcon-Cargo.toml, whose version is always 0.16.2, so the tree's
# own Cargo.toml is what says whether the sources are old. A pre-release
# of that version is older than the release.

reader_bounds_root <- function() {
  starts <- unique(c(
    normalizePath(testthat::test_path("."), mustWork = FALSE),
    normalizePath(getwd(), mustWork = FALSE),
    normalizePath(testthat::test_path(".."), mustWork = FALSE),
    normalizePath(testthat::test_path("../.."), mustWork = FALSE)
  ))
  for (start in starts) {
    if (!nzchar(start) || !dir.exists(start)) {
      next
    }
    dir <- start
    for (i in seq_len(6L)) {
      script <- file.path(dir, "tools", "vendor-readers.sh")
      if (file.exists(file.path(dir, "DESCRIPTION")) && file.exists(script)) {
        return(normalizePath(dir))
      }
      src <- file.path(dir, "00_pkg_src", "dseams")
      if (file.exists(file.path(src, "DESCRIPTION")) &&
          file.exists(file.path(src, "tools", "vendor-readers.sh"))) {
        return(normalizePath(src))
      }
      parent <- dirname(dir)
      if (identical(parent, dir)) {
        break
      }
      dir <- parent
    }
  }
  kept <- kept_source_dir()
  if (length(kept) == 1L && nzchar(kept) &&
      file.exists(file.path(kept, "tools", "vendor-readers.sh"))) {
    return(normalizePath(kept))
  }
  NULL
}

shell_quote <- function(value) {
  paste0("'", gsub("'", "'\\''", as.character(value), fixed = TRUE), "'")
}

# Binary mode and an LF separator. A text-mode writeLines uses CRLF on
# Windows, and sh then fails the shebang of these stubs before the
# version check runs.
write_lf <- function(path, lines) {
  con <- file(path, "wb")
  on.exit(close(con), add = TRUE)
  writeLines(lines, con, sep = "\n", useBytes = TRUE)
}

write_crlf <- function(path, lines) {
  con <- file(path, "wb")
  on.exit(close(con), add = TRUE)
  writeLines(lines, con, sep = "\r\n", useBytes = TRUE)
}

# system2 pastes args into one command and quotes only the program name.
# Quote every argument or the outer shell splits on ';' and expands '$'.
quote_args <- function(args) {
  shQuote(as.character(args))
}

# Directory as the shell that runs vendor-readers.sh names it. On Windows
# that shell is MSYS, and a path written into the wrap file is not an
# argument MSYS can convert. The cd runs from a script so the path is not
# re-parsed as part of system2's command line.
posix_dir <- function(path) {
  path <- normalizePath(path, winslash = "/", mustWork = TRUE)
  script <- tempfile("dseams-pwd-")
  on.exit(unlink(script), add = TRUE)
  write_lf(script, c("#!/bin/sh", "cd \"$1\" && pwd"))
  out <- system2("sh", quote_args(c(script, path)), stdout = TRUE)
  failed <- !is.null(attr(out, "status")) &&
    !identical(as.integer(attr(out, "status")), 0L)
  if (failed || length(out) != 1L || !nzchar(out[[1L]])) {
    stop("sh could not resolve ", path, call. = FALSE)
  }
  out[[1L]]
}

# rustc >= 1.88 and cargo are required before the crate is read. These
# stubs answer that probe. cargo records that the script kept going and
# then stops, so the case does not download chemfiles or build the crate.
write_tool_stubs <- function(dir) {
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  write_lf(file.path(dir, "rustc"), c("#!/bin/sh", "echo 'rustc 1.88.0'"))
  write_lf(
    file.path(dir, "cargo"),
    c(
      "#!/bin/sh",
      "printf '%s\\n' invoked >> \"${CARGO_MARKER}\"",
      "exit 1"
    )
  )
  Sys.chmod(c(file.path(dir, "rustc"), file.path(dir, "cargo")), "755")
  dir
}

plant_reader_core <- function(dir, revision = "v0.16.2", url = NULL) {
  dir.create(file.path(dir, "subprojects"), recursive = TRUE, showWarnings = FALSE)
  dir.create(file.path(dir, "scripts"), recursive = TRUE, showWarnings = FALSE)
  dir.create(file.path(dir, "cmake"), recursive = TRUE, showWarnings = FALSE)
  if (is.null(url)) {
    url <- "https://github.com/lode-org/readcon-core.git"
  }
  writeLines(
    c(paste0("url = ", url), paste0("revision = ", revision)),
    file.path(dir, "subprojects", "readcon-core.wrap")
  )
  sha <- paste(rep("ab", 32L), collapse = "")
  writeLines(
    paste0(
      "CHEMFILES = \"https://github.com/chemfiles/chemfiles/archive/refs/tags/v0.10.4\" ",
      sha
    ),
    file.path(dir, "scripts", "dist_vendor.py")
  )
  writeLines(
    paste0("URL_HASH SHA256=", sha),
    file.path(dir, "cmake", "ChemfilesDep.cmake")
  )
  dir
}

plant_readcon_tree <- function(dir, version) {
  dir.create(file.path(dir, "src"), recursive = TRUE, showWarnings = FALSE)
  dir.create(file.path(dir, "include"), recursive = TRUE, showWarnings = FALSE)
  writeLines(
    c(
      "[package]",
      "name = \"readcon-core\"",
      paste0("version = \"", version, "\"")
    ),
    file.path(dir, "Cargo.toml")
  )
  writeLines("fn main() {}", file.path(dir, "build.rs"))
  writeLines("MIT", file.path(dir, "LICENSE"))
  writeLines("// lib", file.path(dir, "src", "lib.rs"))
  # The header rewrite globs *.h and *.hpp with no nullglob, so each
  # pattern has to match a file or sed stops the script before cargo.
  writeLines("// header", file.path(dir, "include", "readcon-core.hpp"))
  writeLines("// header", file.path(dir, "include", "readcon.h"))
  dir
}

plant_reader_pkg <- function(dir) {
  dir.create(file.path(dir, "tools"), recursive = TRUE, showWarnings = FALSE)
  writeLines("version = \"0.16.2\"", file.path(dir, "tools", "readcon-Cargo.toml"))
  writeLines("# lock", file.path(dir, "tools", "readcon-Cargo.lock"))
  dir
}

# A local tag the wrap revision can clone with no network.
plant_readcon_repo <- function(dir, version) {
  plant_readcon_tree(dir, version)
  dir <- normalizePath(dir, winslash = "/", mustWork = TRUE)
  git <- function(args) {
    status <- system2(
      "git",
      quote_args(c(
        "-C", dir,
        "-c", "user.name=dseams",
        "-c", "user.email=dseams@localhost",
        args
      )),
      stdout = FALSE,
      stderr = FALSE
    )
    if (!identical(as.integer(status), 0L)) {
      stop("git ", paste(args, collapse = " "), " failed in ", dir)
    }
  }
  git(c("init", "-q"))
  git(c("add", "."))
  git(c("commit", "-q", "-m", "readcon"))
  git(c("tag", paste0("v", version)))
  dir
}

# The shell that runs vendor-readers.sh keeps its own PATH. Pasting
# Sys.getenv("PATH") with .Platform$path.sep writes a semicolon-separated
# Windows PATH, and `exec sh` then exits 127 with "sh: not found". The
# stubs directory is assigned, as one quoted word, ahead of this export.
vendor_readers_wrapper_lines <- function() {
  c(
    "#!/bin/sh",
    "set -eu",
    "unset READCON_SRC CHEMFILES_TARBALL DSEAMS_NO_DOWNLOAD",
    'chmod +x "$stubs/rustc" "$stubs/cargo"',
    'export PATH="$stubs:$PATH"'
  )
}

run_vendor_readers <- function(script, core, pkg, stubs, marker, readcon_src = NULL) {
  log <- tempfile("dseams-vreaders-")
  wrapper <- tempfile("dseams-vreaders-run-")
  on.exit(unlink(c(log, wrapper)), add = TRUE)
  stub_path <- paste0("stubs=", shell_quote(stubs))
  if (.Platform$OS.type == "windows") {
    stub_path <- c(stub_path, 'stubs=$(cygpath -u "$stubs") || exit $?')
  }
  lines <- vendor_readers_wrapper_lines()
  unset <- "unset READCON_SRC CHEMFILES_TARBALL DSEAMS_NO_DOWNLOAD"
  at <- match(unset, lines)
  lines <- c(
    lines[seq_len(at)],
    stub_path,
    lines[-seq_len(at)],
    paste0("export CARGO_MARKER=", shell_quote(marker)),
    paste0("export TMPDIR=", shell_quote(dirname(marker)))
  )
  if (!is.null(readcon_src)) {
    lines <- c(lines, paste0("export READCON_SRC=", shell_quote(readcon_src)))
  }
  lines <- c(
    lines,
    paste0(
      "exec sh ", shell_quote(script), " ",
      shell_quote(core), " ", shell_quote(pkg)
    )
  )
  write_lf(wrapper, lines)
  status <- system2("sh", quote_args(wrapper), stdout = log, stderr = log)
  out <- if (file.exists(log)) readLines(log, warn = FALSE) else character()
  list(status = as.integer(status), out = out)
}

expect_readcon_rejected <- function(got, version, marker) {
  text <- paste(got$out, collapse = "\n")
  expect_identical(got$status, 1L, info = text)
  expect_true(
    any(grepl(
      paste0("readcon-core ", version, " is older than 0.16.2"),
      got$out,
      fixed = TRUE
    )),
    info = text
  )
  expect_false(file.exists(marker), info = text)
}

test_that("vendor-readers.sh rejects readcon-core older than 0.16.2", {
  root <- reader_bounds_root()
  expect_false(is.null(root))
  expect_true(nzchar(Sys.which("python3")))
  script <- file.path(root, "tools", "vendor-readers.sh")
  base <- tempfile("dseams-readcon-old-")
  dir.create(base)
  on.exit(unlink(base, recursive = TRUE), add = TRUE)
  stubs <- write_tool_stubs(file.path(base, "stubs"))
  core <- plant_reader_core(file.path(base, "core"))
  src <- plant_readcon_tree(file.path(base, "old"), "0.16.1")
  pkg <- plant_reader_pkg(file.path(base, "pkg"))
  marker <- file.path(base, "cargo-marker")
  got <- run_vendor_readers(script, core, pkg, stubs, marker, src)
  expect_readcon_rejected(got, "0.16.1", marker)
})

test_that("vendor-readers.sh rejects a wrap revision older than 0.16.2", {
  root <- reader_bounds_root()
  expect_false(is.null(root))
  expect_true(nzchar(Sys.which("python3")))
  expect_true(nzchar(Sys.which("git")))
  script <- file.path(root, "tools", "vendor-readers.sh")
  base <- tempfile("dseams-readcon-wrap-")
  dir.create(base)
  on.exit(unlink(base, recursive = TRUE), add = TRUE)
  repo <- plant_readcon_repo(file.path(base, "repo"), "0.16.1")
  stubs <- write_tool_stubs(file.path(base, "stubs"))
  core <- plant_reader_core(
    file.path(base, "core"),
    revision = "v0.16.1",
    url = posix_dir(repo)
  )
  pkg <- plant_reader_pkg(file.path(base, "pkg"))
  marker <- file.path(base, "cargo-marker")
  got <- run_vendor_readers(script, core, pkg, stubs, marker)
  expect_readcon_rejected(got, "0.16.1", marker)
})

test_that("vendor-readers.sh accepts readcon-core 0.16.2 and later", {
  root <- reader_bounds_root()
  expect_false(is.null(root))
  expect_true(nzchar(Sys.which("python3")))
  script <- file.path(root, "tools", "vendor-readers.sh")
  base <- tempfile("dseams-readcon-new-")
  dir.create(base)
  on.exit(unlink(base, recursive = TRUE), add = TRUE)
  stubs <- write_tool_stubs(file.path(base, "stubs"))
  core <- plant_reader_core(file.path(base, "core"))
  for (version in c("0.16.2", "0.16.10", "0.17.0", "0.16.3-rc1")) {
    src <- plant_readcon_tree(file.path(base, paste0("src-", version)), version)
    pkg <- plant_reader_pkg(file.path(base, paste0("pkg-", version)))
    marker <- file.path(base, paste0("cargo-", version))
    unlink(marker)
    got <- run_vendor_readers(script, core, pkg, stubs, marker, src)
    text <- paste(got$out, collapse = "\n")
    expect_false(any(grepl("older than 0.16.2", got$out, fixed = TRUE)), info = text)
    expect_true(file.exists(marker), info = text)
    expect_identical(got$status, 1L, info = text)
  }
})

test_that("vendor-readers.sh rejects a 0.16.2 pre-release", {
  root <- reader_bounds_root()
  expect_false(is.null(root))
  expect_true(nzchar(Sys.which("python3")))
  script <- file.path(root, "tools", "vendor-readers.sh")
  base <- tempfile("dseams-readcon-rc-")
  dir.create(base)
  on.exit(unlink(base, recursive = TRUE), add = TRUE)
  stubs <- write_tool_stubs(file.path(base, "stubs"))
  core <- plant_reader_core(file.path(base, "core"))
  version <- "0.16.2-rc1"
  src <- plant_readcon_tree(file.path(base, "rc"), version)
  # Text-mode writeLines on Windows ends each of these lines with CRLF.
  write_crlf(
    file.path(src, "Cargo.toml"),
    c(
      "[package]",
      "name = \"readcon-core\"",
      paste0("version = \"", version, "\"")
    )
  )
  pkg <- plant_reader_pkg(file.path(base, "pkg"))
  marker <- file.path(base, "cargo-marker")
  got <- run_vendor_readers(script, core, pkg, stubs, marker, src)
  expect_readcon_rejected(got, version, marker)
})

test_that("a semicolon PATH hides sh and the bounds wrapper does not export one", {
  lines <- vendor_readers_wrapper_lines()
  expect_true(any(lines == "export PATH=\"$stubs:$PATH\""))
  expect_false(any(grepl("Sys.getenv", lines, fixed = TRUE)))
  raw_lines <- charToRaw(paste(lines, collapse = "\n"))
  expect_false(as.raw(13L) %in% raw_lines)

  stub_dir <- tempfile("dseams-lf-stubs-")
  write_tool_stubs(stub_dir)
  on.exit(unlink(stub_dir, recursive = TRUE), add = TRUE)
  stub_raw <- readBin(file.path(stub_dir, "rustc"), "raw", 200L)
  expect_true(as.raw(10L) %in% stub_raw)
  expect_false(as.raw(13L) %in% stub_raw)

  # The Windows run exported R's PATH. That value uses ';' and native
  # directories, so the shell reported `exec: sh: not found` and exited
  # 127. The same string, built here from this process PATH, fails the
  # same way. The wrapper above keeps the shell PATH and only prepends
  # the stubs directory.
  broken <- tempfile("dseams-winpath-")
  path_file <- tempfile("dseams-winpath-value-")
  log <- tempfile("dseams-winpath-log-")
  on.exit(unlink(c(broken, path_file, log)), add = TRUE)
  # The path value stays in a file. system2 would hand a ';' argument to
  # the outer shell, which splits on it before sh starts.
  write_lf(broken, c(
    "#!/bin/sh",
    "export PATH=\"$(cat \"$1\")\"",
    # exec in a subshell, so this harness can report the status the
    # Windows run saw. system2 itself stays at 0.
    "out=$(exec sh -c 'echo reached' 2>&1)",
    "status=$?",
    "printf '%s\\n' \"$out\"",
    "printf '%s\\n' \"$status\"",
    "exit 0"
  ))
  write_lf(
    path_file,
    paste(
      c(
        stub_dir,
        "C:/rtools45/usr/bin",
        gsub(":", ";", Sys.getenv("PATH"), fixed = TRUE)
      ),
      collapse = ";"
    )
  )
  status <- system2(
    "sh",
    quote_args(c(broken, path_file)),
    stdout = log,
    stderr = log
  )
  text <- paste(readLines(log, warn = FALSE), collapse = "\n")
  expect_identical(as.integer(status), 0L, info = text)
  expect_true(grepl("exec: sh: not found", text, fixed = TRUE), info = text)
  expect_true(any(readLines(log, warn = FALSE) == "127"), info = text)
})
