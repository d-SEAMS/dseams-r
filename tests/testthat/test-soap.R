# Copyright (c) d-SEAMS developers
test_that("the SOAP spectra come from either route", {
  sys <- seams_system_new()
  expect_error(seams_soap(sys))
  seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
  default <- seams_soap(sys, n_max = 3L, l_max = 2L)
  expect_identical(ncol(default), seams_system_count(sys))
  expect_true(max(default) > 0)
  if (nrow(default) != 18L) {
    # The rgdesc backend has a route of its own.
    expect_error(seams_soap(sys, route = "angle"))
    skip("the engine has the rgdesc backend")
  }
  for (route in c("component", "angle")) {
    named <- seams_soap(sys, n_max = 3L, l_max = 2L, route = route)
    expect_true(max(abs(named - default)) <= 1e-14 * max(default))
  }
  expect_error(seams_soap(sys, route = "banana"))
  expect_error(seams_soap(sys, n_max = 0L))
})
