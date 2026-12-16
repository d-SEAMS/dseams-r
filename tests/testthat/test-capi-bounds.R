# Copyright (c) d-SEAMS developers

test_that("ring and monolayer depth reject INT_MAX and a negative monolayer depth", {
  sys <- seams_system_new()
  expect_error(
    seams_rings(sys, max_depth = .Machine$integer.max),
    "max_depth"
  )
  expect_error(
    seams_monolayer(sys, max_depth = .Machine$integer.max),
    "depth"
  )
  expect_error(seams_monolayer(sys, max_depth = -1L), "depth")
})

test_that("the Windows registrar link line passes DLLFLAGS", {
  candidates <- c(
    "src/Makevars.win",
    file.path("..", "..", "src", "Makevars.win"),
    file.path("..", "00_pkg_src", "dseams", "src", "Makevars.win"),
    file.path("..", "..", "00_pkg_src", "dseams", "src", "Makevars.win")
  )
  hit <- candidates[file.exists(candidates)]
  skip_if(
    !length(hit),
    "Makevars.win is absent from this installation"
  )
  lines <- readLines(hit[[1L]])
  dll <- grep("^dseams_capi\\.dll:", lines)
  expect_length(dll, 1L)
  link <- lines[dll[[1L]] + 2L]
  expect_match(link, "SHLIB_LINK")
  expect_match(link, "DLLFLAGS")
})

test_that("the Unix registrar link selects @loader_path on Darwin", {
  candidates <- c(
    "src/Makevars.in",
    file.path("..", "..", "src", "Makevars.in"),
    file.path("..", "00_pkg_src", "dseams", "src", "Makevars.in"),
    file.path("..", "..", "00_pkg_src", "dseams", "src", "Makevars.in")
  )
  hit <- candidates[file.exists(candidates)]
  skip_if(
    !length(hit),
    "Makevars.in is absent from this installation"
  )
  text <- paste(readLines(hit[[1L]], warn = FALSE), collapse = "\n")
  expect_match(text, "CAPI_UNAME := $(shell uname -s)", fixed = TRUE)
  expect_match(text, "ifeq ($(CAPI_UNAME),Darwin)", fixed = TRUE)
  expect_match(text, "PKG_LIBS += -Wl,-install_name,@loader_path/dseams.so", fixed = TRUE)
  expect_false(grepl("install_name_tool", text, fixed = TRUE))
  expect_match(text, "-Wl,-rpath,'$$ORIGIN'", fixed = TRUE)
})
