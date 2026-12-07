# Copyright (c) d-SEAMS developers

test_that("directed dimers retain stable IDs and distinguish a returning bond", {
  path <- tempfile(fileext = ".lammpstrj")
  on.exit(unlink(path), add = TRUE)
  writeLines(c(
    "ITEM: TIMESTEP", "0", "ITEM: NUMBER OF ATOMS", "6",
    "ITEM: BOX BOUNDS pp pp pp", "0 10", "0 10", "0 10",
    "ITEM: ATOMS id mol type x y z",
    "11 1 2 2.00 2.00 2.00", "12 1 1 3.00 2.00 2.00",
    "13 1 1 1.04 2.76 2.00", "21 2 2 4.80 2.00 2.00",
    "22 2 1 5.80 2.00 2.00", "23 2 1 4.80 2.96 2.00"
  ), path)
  sys <- seams_system_new()
  seams_system_read(sys, path, type = -1L)
  edges <- seams_directed_hbonds(sys, donor_types = 2L,
                                  acceptor_types = 2L, hydrogen_type = 1L)
  expect_identical(edges$donor, 11L)
  expect_identical(edges$hydrogen, 12L)
  expect_identical(edges$acceptor, 21L)
  expect_equal(edges$d_DA, 2.8, tolerance = 1e-12)
  expect_equal(edges$d_AH, 1.8, tolerance = 1e-12)
  expect_equal(edges$angle, 0, tolerance = 1e-10)

  lifetime <- seams_hbond_lifetime_new(max_lag = 2L, dt = 0.5)
  seams_hbond_lifetime_push(lifetime, rbind(edges, edges))
  seams_hbond_lifetime_push(lifetime, edges[FALSE, ])
  seams_hbond_lifetime_push(lifetime, edges)
  curve <- seams_hbond_lifetime_curve(lifetime)
  expect_equal(curve$lag_time, c(0, 0.5, 1))
  expect_equal(curve$intermittent, c(1, 0, 1))
  expect_equal(curve$continuous, c(1, 0, 0))
  expect_equal(curve$n_origins, c(3, 2, 1))
  fit <- seams_hbond_lifetime_fit(lifetime)
  expect_named(fit, c("tau_c_int", "tau_c_exp", "tau_s_int", "tau_s_exp"))
  expect_true(is.finite(fit[["tau_c_int"]]) && fit[["tau_c_int"]] >= 0)
  expect_true(is.finite(fit[["tau_s_int"]]) && fit[["tau_s_int"]] >= 0)
})

test_that("the accumulator distinguishes direction and rejects invalid parameters", {
  expect_error(seams_hbond_lifetime_new(max_lag = 1L, dt = 0))
  expect_error(seams_hbond_lifetime_new(max_lag = -1L, dt = 1))
  expect_error(seams_hbond_lifetime_new(max_lag = 1L, dt = 1, origin_stride = 0L))
  for (directed in c(TRUE, FALSE)) {
    lifetime <- seams_hbond_lifetime_new(max_lag = 1L, dt = 1,
                                         directed = directed)
    seams_hbond_lifetime_push(lifetime, data.frame(donor = 11L, acceptor = 21L))
    seams_hbond_lifetime_push(lifetime, data.frame(donor = 21L, acceptor = 11L))
    curve <- seams_hbond_lifetime_curve(lifetime)
    expect_equal(curve$intermittent, c(1, as.numeric(!directed)))
    expect_equal(curve$continuous, c(1, as.numeric(!directed)))
  }
})
