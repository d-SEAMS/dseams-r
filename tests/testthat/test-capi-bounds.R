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
  expect_gte(length(hit), 1L)
  if (!length(hit)) {
    return()
  }
  lines <- readLines(hit[[1L]])
  dll <- grep("^dseams_capi\\.dll:", lines)
  expect_length(dll, 1L)
  link <- lines[dll[[1L]] + 2L]
  expect_match(link, "SHLIB_LINK")
  expect_match(link, "DLLFLAGS")
})
