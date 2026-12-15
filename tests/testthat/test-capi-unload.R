# Copyright (c) d-SEAMS developers

test_that("reload after library.dynam.unload still runs finalizers and the C API", {
  script <- tempfile(fileext = ".R")
  writeLines(
    c(
      "suppressPackageStartupMessages(library(dseams))",
      "sys <- seams_system_new()",
      "life <- seams_hbond_lifetime_new(2L, 0.5)",
      "stopifnot(inherits(sys, 'dseams_system'), inherits(life, 'dseams_hbond_lifetime'))",
      "rm(sys, life)",
      "gc()",
      "held <- seams_system_new()",
      "rm(held)",
      "lib <- system.file(package = 'dseams')",
      "capi <- file.path(lib, 'libs', paste0('dseams_capi', .Platform$dynlib.ext))",
      "library.dynam.unload('dseams', lib)",
      "gc()",
      "dyn.unload(capi)",
      "gc()",
      "dyn.load(capi, local = TRUE)",
      "library.dynam('dseams', 'dseams', dirname(lib))",
      "unloadNamespace('dseams')",
      "gc()",
      "suppressPackageStartupMessages(library(dseams))",
      "third <- seams_system_new()",
      "n <- seams_system_read(third, dseams_example('ice1h.lammpstrj'))",
      "stopifnot(inherits(third, 'dseams_system'), n == 128L)",
      "rm(third)",
      "gc()",
      "nm <- Sys.which('nm')",
      "stopifnot(nzchar(nm))",
      "imports <- system2(nm, c('-D', capi), stdout = TRUE, stderr = TRUE)",
      "hit <- imports[grepl('seams_r_system', imports)]",
      "if (!length(hit) || !any(grepl(' U ', hit))) stop('registrar does not import seams_r_system')",
      "cat('reload-ok\\n')"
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
  expect_match(log, "reload-ok")
})
