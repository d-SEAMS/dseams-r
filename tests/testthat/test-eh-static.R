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
  if (file.exists(compat)) {
    header <- eh_text(compat)
    expect_true(grepl(
      "#elif defined(SEAMS_EH_STATIC)\n#define SEAMS_EH_API\n#else",
      header,
      fixed = TRUE
    ))
  } else {
    expect_false(file.exists(compat))
  }
})
