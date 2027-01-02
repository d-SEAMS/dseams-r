# Copyright (c) d-SEAMS developers

test_that("libseams routines are registered on dseams_capi", {
  main <- names(getDLLRegisteredRoutines("dseams")$.Call)
  expect_false("seams_r_system" %in% main)
  expect_false("seams_r_voronoi" %in% main)
  expect_false("seams_r_brine" %in% main)
  expect_true("dseams_capi" %in% names(getLoadedDLLs()))
  capi <- names(getDLLRegisteredRoutines("dseams_capi")$.Call)
  expect_true("seams_r_system" %in% capi)
  expect_true("seams_r_voronoi" %in% capi)
  expect_true("seams_r_directed_hbonds" %in% capi)
  expect_true("seams_r_brine" %in% capi)
  expect_setequal(capi, .capi_syms)
  expect_identical(length(capi), 82L)
  sys <- seams_system_new()
  expect_s3_class(sys, "dseams_system")
  expect_identical(seams_system_count(sys), 0L)
})
