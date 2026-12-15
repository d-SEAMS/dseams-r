# Copyright (c) d-SEAMS developers

test_that("the registrar path prefers libs/<arch> and falls back to libs and src", {
  ext <- .Platform$dynlib.ext
  so <- paste0("dseams_capi", ext)
  root <- tempfile("capi-arch")
  dir.create(file.path(root, "libs", "x64"), recursive = TRUE)
  dir.create(file.path(root, "src"), recursive = TRUE)
  libs <- file.path(root, "libs", so)
  arch <- file.path(root, "libs", "x64", so)
  src <- file.path(root, "src", so)
  file.create(libs, arch, src)

  expect_identical(dseams:::dseams_capi_path(root, arch = "x64"), arch)
  expect_identical(dseams:::dseams_capi_path(root, arch = ""), libs)

  unlink(arch)
  expect_identical(dseams:::dseams_capi_path(root, arch = "x64"), libs)
  unlink(libs)
  expect_identical(dseams:::dseams_capi_path(root, arch = ""), src)

  installed <- normalizePath(getLoadedDLLs()[["dseams_capi"]][["path"]])
  expect_identical(
    normalizePath(dseams:::dseams_capi_path(system.file(package = "dseams"))),
    installed
  )
})

test_that("reload after library.dynam.unload still runs finalizers and the C API", {
  lib <- system.file(package = "dseams")
  capi <- dseams:::dseams_capi_path(lib)
  expect_true(file.exists(capi))
  script <- tempfile(fileext = ".R")
  writeLines(
    c(
      "capi <- commandArgs(trailingOnly = TRUE)[[1L]]",
      "stopifnot(file.exists(capi))",
      "dyn.load(capi, local = FALSE, now = TRUE)",
      "dll <- getLoadedDLLs()[['dseams_capi']]",
      "addr <- getDLLRegisteredRoutines(dll)$.Call[['seams_r_system']]$address",
      "alone <- .Call(addr)",
      "stopifnot(typeof(alone) == 'externalptr')",
      "rm(alone)",
      "invisible(gc())",
      "dyn.unload(capi)",
      "invisible(gc())",
      "cat('alone-ok\\n')",
      "suppressPackageStartupMessages(library(dseams))",
      "lib <- system.file(package = 'dseams')",
      "again <- dseams:::dseams_capi_path(lib)",
      "stopifnot(normalizePath(again) == normalizePath(capi))",
      "sys <- seams_system_new()",
      "life <- seams_hbond_lifetime_new(2L, 0.5)",
      "stopifnot(inherits(sys, 'dseams_system'), inherits(life, 'dseams_hbond_lifetime'))",
      "rm(sys, life)",
      "invisible(gc())",
      "held <- seams_system_new()",
      "rm(held)",
      "invisible(gc())",
      "library.dynam.unload('dseams', lib)",
      "invisible(gc())",
      "stopifnot(is.null(getLoadedDLLs()[['dseams']]))",
      "stopifnot('dseams_capi' %in% names(getLoadedDLLs()))",
      "still <- seams_system_new()",
      "stopifnot(inherits(still, 'dseams_system'))",
      "n <- seams_system_read(still, dseams_example('ice1h.lammpstrj'))",
      "stopifnot(n == 128L)",
      "rm(still)",
      "invisible(gc())",
      "dyn.unload(getLoadedDLLs()[['dseams_capi']][['path']])",
      "invisible(gc())",
      "library.dynam('dseams', 'dseams', dirname(lib))",
      "dyn.load(again, local = TRUE, now = TRUE)",
      "unloadNamespace('dseams')",
      "invisible(gc())",
      "suppressPackageStartupMessages(library(dseams))",
      "third <- seams_system_new()",
      "n <- seams_system_read(third, dseams_example('ice1h.lammpstrj'))",
      "stopifnot(inherits(third, 'dseams_system'), n == 128L)",
      "rm(third)",
      "invisible(gc())",
      "cat('reload-ok\\n')"
    ),
    script
  )
  out <- tempfile()
  status <- system2(
    file.path(R.home("bin"), "Rscript"),
    c("--vanilla", script, capi),
    stdout = out,
    stderr = out,
    env = c(
      paste0("R_LIBS=", paste(.libPaths(), collapse = .Platform$path.sep)),
      paste0("R_LIBS_USER=", paste(.libPaths(), collapse = .Platform$path.sep))
    )
  )
  log <- paste(readLines(out, warn = FALSE), collapse = "\n")
  expect_identical(status, 0L, info = log)
  expect_match(log, "alone-ok")
  expect_match(log, "reload-ok")
})
