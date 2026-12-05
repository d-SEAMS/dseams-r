# Copyright (c) d-SEAMS developers
test_that("a periodic site's cell includes its six neighbour images", {
  path <- tempfile(fileext = ".lammpstrj")
  on.exit(unlink(path), add = TRUE)
  writeLines(c(
    "ITEM: TIMESTEP", "0", "ITEM: NUMBER OF ATOMS", "1",
    "ITEM: BOX BOUNDS pp pp pp", "0 3", "0 3", "0 3",
    "ITEM: ATOMS id type x y z", "17 1 1.0 1.0 1.0"
  ), path)
  sys <- seams_system_new()
  seams_system_read(sys, path)
  cells <- seams_voronoi(sys)
  expect_equal(cells$volumes, 27, tolerance = 1e-12)
  expect_equal(cells$surface_areas, 54, tolerance = 1e-12)
  expect_identical(cells$site_offsets, c(0L, 6L))
  expect_equal(cells$face_areas, rep(9, 6), tolerance = 1e-12)
  expect_identical(cells$neighbours, rep(1L, 6))
  expect_identical(dim(cells$shifts), c(6L, 3L))
  shifts <- apply(cells$shifts, 1L, paste, collapse = ",")
  expect_setequal(shifts, c("-1,0,0", "1,0,0", "0,-1,0", "0,1,0", "0,0,-1", "0,0,1"))
  expect_identical(cells$face_offsets, seq.int(0L, 24L, 4L))
  expect_identical(dim(cells$vertex_offsets), c(24L, 3L))
  expect_true(all(abs(cells$vertex_offsets) <= 1.5 + 1e-12))
  expect_error(seams_voronoi(sys, seed_radius = -1))
})
