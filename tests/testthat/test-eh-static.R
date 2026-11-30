# Copyright (c) d-SEAMS developers

# seams-core marks RangeError and BoxError dllimport unless the
# translation unit is libyodaLib (SEAMS_EH_EXPORT). This package compiles
# exception_typeinfo.cpp into the same shared library, so the Windows
# link looks for __imp_ vtables it does not define. SEAMS_EH_STATIC keeps
# those classes in this module. vendor.sh writes that branch into the
# copied header until the pin carries it.

eh_root <- function() {
  # R CMD check runs tests from a copy under the check directory. The
  # package source, including Makevars.win, is 00_pkg_src/dseams there.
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
    for (i in seq_len(8L)) {
      if (file.exists(file.path(dir, "DESCRIPTION")) &&
          file.exists(file.path(dir, "src", "Makevars.win"))) {
        return(normalizePath(dir))
      }
      src <- file.path(dir, "00_pkg_src", "dseams")
      if (file.exists(file.path(src, "DESCRIPTION")) &&
          file.exists(file.path(src, "src", "Makevars.win"))) {
        return(normalizePath(src))
      }
      parent <- dirname(dir)
      if (identical(parent, dir)) {
        break
      }
      dir <- parent
    }
  }
  kept <- tryCatch(kept_source_dir(), error = function(e) character())
  if (length(kept) == 1L && nzchar(kept) &&
      file.exists(file.path(kept, "src", "Makevars.win"))) {
    return(normalizePath(kept))
  }
  NULL
}

eh_text <- function(path) {
  paste(readLines(path, warn = FALSE), collapse = "\n")
}

eh_vendor_block <- function(vendor) {
  lines <- readLines(vendor, warn = FALSE)
  start <- which(lines == "compat=\"$dest/include/compiler_compat.hpp\"")
  end <- which(startsWith(lines, "# A tree unpacked"))
  if (length(start) != 1L || length(end) != 1L || end[[1L]] <= start[[1L]]) {
    stop("vendor.sh EH static block markers moved", call. = FALSE)
  }
  lines[start[[1L]]:(end[[1L]] - 1L)]
}

# Binary mode and an LF separator. A text-mode writeLines uses CRLF on
# Windows, and sh then fails to open the sourced script before the
# vendor check runs.
eh_write_lf <- function(path, lines) {
  con <- file(path, "wb")
  writeLines(lines, con, sep = "\n", useBytes = TRUE)
  close(con)
}

# Run the vendor.sh compiler_compat.hpp edit against one header, in a
# temp tree, so the directive check can be tried without copying the engine.
eh_run_vendor_block <- function(vendor, header) {
  dest <- tempfile("eh-vendor-")
  dir.create(file.path(dest, "include"), recursive = TRUE)
  eh_write_lf(file.path(dest, "include", "compiler_compat.hpp"), header)
  body <- file.path(dest, "body.sh")
  eh_write_lf(body, eh_vendor_block(vendor))
  run <- file.path(dest, "run.sh")
  eh_write_lf(run, c("#!/bin/sh", "dest=$1", ". \"$2\""))
  log <- file.path(dest, "log.txt")
  status <- system2("sh", c(run, dest, body), stdout = log, stderr = log)
  kept <- file.path(dest, "include", "compiler_compat.hpp")
  list(
    status = as.integer(status),
    header = readLines(kept, warn = FALSE),
    log = if (file.exists(log)) readLines(log, warn = FALSE) else character()
  )
}

test_that("the bundled build keeps exception types in this module", {
  root <- eh_root()
  expect_false(is.null(root))
  if (is.null(root)) {
    return(invisible())
  }
  win <- eh_text(file.path(root, "src", "Makevars.win"))
  expect_true(grepl("-DSEAMS_EH_STATIC", win, fixed = TRUE))
  conf <- eh_text(file.path(root, "configure"))
  expect_true(grepl("-DSEAMS_EH_STATIC", conf, fixed = TRUE))
  vendor <- eh_text(file.path(root, "tools", "vendor.sh"))
  expect_true(grepl("SEAMS_EH_STATIC", vendor, fixed = TRUE))
  compat <- file.path(root, "src", "seams", "include", "compiler_compat.hpp")
  if (!file.exists(compat)) {
    testthat::skip("vendored compiler_compat.hpp is absent")
  }
  lines <- readLines(compat, warn = FALSE)
  elif_hit <- grepl("^#elif defined\\(SEAMS_EH_STATIC\\)$", lines)
  api_hit <- grepl("^#define SEAMS_EH_API$", lines)
  expect_true(any(elif_hit))
  expect_true(any(api_hit))
  idx <- which(elif_hit)
  if (length(idx) >= 1L) {
    expect_identical(lines[idx[[1L]] + 1L], "#define SEAMS_EH_API")
    expect_identical(lines[idx[[1L]] + 2L], "#else")
  }
})

test_that("vendor.sh rejects a header that keeps the comment and drops the SEAMS_EH_EXPORT #else", {
  root <- eh_root()
  expect_false(is.null(root))
  if (is.null(root)) {
    return(invisible())
  }
  header <- c(
    "// libyodaLib and every other translation unit dllimports it. MSVC matches",
    "#if defined(_WIN32)",
    "#define SEAMS_EH_API __declspec(dllimport)",
    "#endif"
  )
  got <- eh_run_vendor_block(file.path(root, "tools", "vendor.sh"), header)
  expect_true(length(got$status) == 1L && got$status != 0L)
  expect_false(any(grepl("^#elif defined\\(SEAMS_EH_STATIC\\)$", got$header)))
  expect_identical(got$status, 1L)
  expect_true(any(grepl(
    "has no SEAMS_EH_EXPORT branch to extend",
    got$log,
    fixed = TRUE
  )))
  expect_identical(got$header, header)
  expect_false(any(grepl("#elif", got$header, fixed = TRUE)))
})
