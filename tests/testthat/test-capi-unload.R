# Copyright (c) d-SEAMS developers

test_that("unloadNamespace and gc leave extptr finalizers mapped", {
  script <- tempfile(fileext = ".R")
  writeLines(
    c(
      "suppressPackageStartupMessages(library(dseams))",
      "sys <- seams_system_new()",
      "other <- seams_system_new()",
      "n <- seams_system_read(sys, dseams_example('ice1h.lammpstrj'))",
      "stopifnot(inherits(sys, 'dseams_system'), inherits(other, 'dseams_system'), n == 128L)",
      "unloadNamespace('dseams')",
      "gc()",
      "cat('unload-ok\\n')"
    ),
    script
  )
  out <- tempfile()
  status <- system2(
    file.path(R.home("bin"), "Rscript"),
    c("--vanilla", script),
    stdout = out,
    stderr = out,
    env = c(
      paste0("R_LIBS=", paste(.libPaths(), collapse = .Platform$path.sep)),
      paste0("R_LIBS_USER=", paste(.libPaths(), collapse = .Platform$path.sep))
    )
  )
  log <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_identical(status, 0L, info = log)
  expect_match(log, "unload-ok")
})
