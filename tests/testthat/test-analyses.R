# Copyright (c) d-SEAMS developers
# Every analysis against an answer that a few lines of R can work out.

shortest <- function(d, edge) d - edge * round(d / edge)

gas <- function(n, edge) {
  set.seed(20270102)
  matrix(runif(3 * n, 0, edge), ncol = 3)
}

# Distances from one atom to some others, and the directions, nearest first.
shell_of <- function(xyz, edge, centre, partners = seq_len(nrow(xyz))) {
  partners <- setdiff(partners, centre)
  d <- shortest(sweep(xyz[partners, , drop = FALSE], 2, xyz[centre, ]), edge)
  r <- sqrt(rowSums(d^2))
  rank <- order(r)
  list(r = r[rank], u = (d / r)[rank, , drop = FALSE])
}

order_of <- function(u) {
  n <- nrow(u)
  cosines <- tcrossprod(u)[upper.tri(diag(n))]
  1 - 9 / (2 * n * (n - 1)) * sum((cosines + 1 / 3)^2)
}

hexagon <- function(pull = 0) {
  angle <- 2 * pi * (0:5) / 6
  radius <- 2.75 + c(pull, 0, 0, 0, 0, 0)
  cbind(15 + radius * cos(angle), 15 + radius * sin(angle), 15)
}

test_that("a frame from R vectors comes back as it went in", {
  xyz <- gas(40, 9) + 2
  box <- c(1, 2, 0.5, 12, 13, 14, 1.5, 0.5, 0.25)
  types <- rep_len(1:3, 40)
  ids <- 100L + 2L * seq_len(40)
  molecules <- rep(1:8, each = 5)
  frame <- dseams_frame(xyz, box, types, ids, molecules)
  expect_s3_class(frame, "dseams_frame")
  back <- as.data.frame(frame)
  expect_identical(back$type, types)
  expect_identical(back$id, ids)
  expect_identical(back$molecule, molecules)
  expect_identical(unname(as.matrix(back[c("x", "y", "z")])), xyz)
  expect_identical(unname(positions(frame)), xyz)
  expect_equal(unname(seams_system_box(dseams:::.sys(frame))), box)
  expect_output(summary(frame), "R vectors")
})

test_that("the four forms of a cell agree", {
  xyz <- gas(20, 10)
  box <- function(cell) seams_system_box(dseams:::.sys(dseams_frame(xyz, cell)))
  expect_identical(box(10), box(c(10, 10, 10)))
  expect_identical(box(10), box(diag(10, 3)))
  expect_identical(box(10), box(c(0, 0, 0, 10, 10, 10, 0, 0, 0)))
  tilted <- rbind(c(10, 0, 0), c(1, 11, 0), c(2, 3, 12))
  expect_equal(unname(box(tilted)), c(0, 0, 0, 10, 11, 12, 1, 2, 3))
  expect_error(dseams_frame(xyz, t(tilted)), "in each row")
  expect_error(dseams_frame(xyz, c(1, 2)), "nine numbers")
  expect_error(dseams_frame(xyz[, 1:2], 10), "three numeric columns")
  expect_error(dseams_frame(xyz, 10, types = 1:3), "one number for each atom")
})

test_that("the generics give a frame from vectors the result of a file", {
  path <- dseams_example("ice1h.lammpstrj")
  file <- read_frame(path, type = -1L)
  all <- as.data.frame(file)
  box <- seams_system_box(dseams:::.sys(file))
  own <- dseams_frame(all[c("x", "y", "z")], box, all$type, all$id, all$molecule)
  expect_identical(chill_plus(own)$name, chill_plus(file)$name)
  expect_identical(primitive_rings(own)$n, primitive_rings(file)$n)
  expect_equal(steinhardt(own)$ql, steinhardt(file)$ql)
})

test_that("set_positions moves both handles of a frame", {
  xyz <- gas(30, 10)
  frame <- dseams_frame(xyz, 10)
  moved <- (xyz + 1) %% 10
  expect_identical(set_positions(frame, moved), frame)
  expect_identical(unname(positions(frame)), moved)
  expect_identical(unname(seams_system_positions(dseams:::.sys(frame))), moved)
  expect_identical(unname(as.matrix(as.data.frame(frame)[5:7])), moved)
  set_positions(frame, moved, cell = 11)
  expect_equal(seams_system_box(dseams:::.sys(frame))[["lx"]], 11)
  expect_error(set_positions(frame, moved[-1, ]))
  broken <- moved
  broken[3, 2] <- NaN
  expect_error(set_positions(frame, broken))
  expect_identical(unname(positions(frame)), moved)
})

test_that("staged positions are the same positions", {
  sys <- seams_system_new()
  xyz <- gas(25, 10)
  seams_system_set_atoms(sys, xyz, c(0, 0, 0, 10, 10, 10, 0, 0, 0))
  seams_system_stage_positions(sys)
  seams_system_set_positions(sys, rev(xyz) |> matrix(ncol = 3))
  expect_identical(unname(seams_system_positions(sys)), matrix(rev(xyz), ncol = 3))
  seams_system_stage_positions(sys, FALSE)
  seams_system_set_positions(sys, xyz)
  expect_identical(unname(seams_system_positions(sys)), xyz)
})

test_that("tetrahedral order follows its definition", {
  xyz <- gas(80, 12)
  frame <- dseams_frame(xyz, 12)
  want <- vapply(1:80, function(i) order_of(shell_of(xyz, 12, i)$u[1:4, ]), 0)
  expect_equal(tetrahedral_order(frame), want, tolerance = 1e-10)
  within <- vapply(1:80, function(i) {
    shell <- shell_of(xyz, 12, i)
    inside <- shell$r <= 4.5
    if (sum(inside) < 4) NaN else order_of(shell$u[inside, ])
  }, 0)
  expect_equal(tetrahedral_order(frame, cutoff = 4.5), within, tolerance = 1e-10)
  some <- seq(2, 80, by = 2)
  chosen <- vapply(c(5, 80, 1), function(i) order_of(shell_of(xyz, 12, i, some)$u[1:4, ]), 0)
  expect_equal(tetrahedral_order(frame, centres = c(5, 80, 1), partners = some), chosen,
               tolerance = 1e-10)
  expect_error(tetrahedral_order(frame, centres = 81), "between 1 and 80")
  expect_error(tetrahedral_order(frame, partners = integer()), "at least one atom")
})

test_that("the local structure index follows its definition", {
  xyz <- gas(80, 12)
  want <- vapply(1:80, function(i) {
    r <- shell_of(xyz, 12, i)$r
    n <- sum(r <= 3.7)
    if (n == 0) return(NaN)
    gaps <- diff(r[seq_len(n + 1)])
    mean((gaps - mean(gaps))^2)
  }, 0)
  expect_equal(local_structure_index(dseams_frame(xyz, 12)), want, tolerance = 1e-10)
})

test_that("hydrogen bonds have their atoms and their geometry", {
  # The donor sits at the lower face, and the acceptor at the upper one.
  xyz <- rbind(c(0.4, 5, 5), c(19.5, 5.2, 5), c(0.7, 5.9, 5),
               c(17.7, 5, 5), c(17.4, 5.9, 5), c(17.4, 4.1, 5))
  frame <- dseams_frame(xyz, 20, types = c(1, 2, 2, 1, 2, 2), molecules = rep(1:2, each = 3))
  bonds <- hydrogen_bonds(frame)
  expect_identical(nrow(bonds), 1L)
  expect_identical(unlist(bonds[1, 1:3]), c(donor = 1L, acceptor = 4L, hydrogen = 2L))
  expect_equal(bonds$distance, 2.7)
  to_donor <- shortest(xyz[1, ] - xyz[4, ], 20)
  to_hydrogen <- shortest(xyz[2, ] - xyz[4, ], 20)
  cosine <- sum(to_donor * to_hydrogen) / sqrt(sum(to_donor^2) * sum(to_hydrogen^2))
  expect_equal(bonds$angle, acos(cosine) * 180 / pi)
  water <- read_frame(dseams_example("exampleTraj.lammpstrj"), type = -1L)
  all <- hydrogen_bonds(water, oxygen_type = 2L, hydrogen_type = 1L)
  expect_identical(nrow(all), seams_hbonds(dseams:::.sys(water), oxygen_type = 2L, hydrogen_type = 1L))
})

test_that("Voronoi cells fill the box", {
  frame <- dseams_frame(gas(40, 10), 10)
  plain <- voronoi_cells(frame)
  expect_equal(sum(plain$cells$volume), 1000)
  expect_identical(nrow(plain$faces), sum(plain$cells$faces))
  expect_equal(as.vector(tapply(plain$faces$area, plain$faces$atom, sum)), plain$cells$surface_area)
  expect_equal(voronoi_cells(frame, radii = rep(1.3, 40))$cells, plain$cells)
  radii <- 0.8 + 0.5 * (seq_len(40) %% 3)
  mixed <- voronoi_cells(frame, radii = radii)
  expect_equal(sum(mixed$cells$volume), 1000)
  expect_gt(sum(mixed$cells$volume[radii > 1.5]), sum(plain$cells$volume[radii > 1.5]))
  expect_error(voronoi_cells(frame, radii = radii[-1]))
})

test_that("rings have an area and a winding", {
  flat <- dseams_frame(hexagon(), 30)
  expect_equal(ring_coverage(flat), c(xy = 1.5 * sqrt(3) * 2.75^2, xz = 0, yz = 0))
  expect_identical(ring_winding(flat), data.frame(size = 6L, winding = 0L, contractible = TRUE))
  chain <- dseams_frame(cbind(3 * (0:4) + 0.5, 15, 15), c(15, 30, 30))
  around <- ring_winding(chain)
  expect_identical(abs(around$winding), 1L)
  expect_false(around$contractible)
  expect_identical(ring_winding(chain, along = "y")$winding, 0L)
})

test_that("densities count the atoms of a lattice", {
  xyz <- as.matrix(expand.grid(1:4, 1:4, 1:4)) * 2 - 1
  frame <- dseams_frame(xyz, 8, types = ifelse(xyz[, 1] < 4, 2, 1))
  layers <- density_profile(frame, bins = 4, along = "x")
  expect_equal(layers$coordinate, c(0.125, 0.375, 0.625, 0.875))
  expect_equal(layers$number, rep(0.125, 4))
  expect_equal(layers$volume, rep(128, 4))
  heavy <- density_profile(frame, bins = 4, along = c(0, 0, 3), masses = rep(2, 64))
  expect_equal(heavy$number, density_profile(frame, bins = 4)$number)
  expect_equal(heavy$mass, 2 * heavy$number)
  expect_equal(density_profile(frame, type = 2, bins = 4, along = "x")$number, c(0.125, 0.125, 0, 0))
  expect_error(density_profile(frame, bins = 0), "at least one")
  expect_error(density_profile(frame, masses = 1:3), "one number for each atom")
})

test_that("a tube has an axis, shells and contacts", {
  angle <- 2 * pi * (0:11) / 12
  ring <- cbind(10 + 6 * cos(angle), 10 + 6 * sin(angle))
  wall <- do.call(rbind, lapply(0:9, function(k) cbind(ring, 2 * k + 0.5)))
  guests <- cbind(10, 10, 2 * (0:9) + 0.5)
  tube <- dseams_frame(rbind(guests, wall), 20, types = rep(1:2, c(10, 120)))
  pore <- pore_frame(tube, along = "z", framework_type = 2)
  expect_equal(pore$axis, c(0, 0, 1))
  expect_equal(pore$centre[1:2], c(10, 10))
  expect_equal(pore$fractional_centre[1:2], c(0.5, 0.5))
  expect_identical(pore$edge, "z")
  placed <- pore_frame(tube, along = c(2, 0, 0), centre = c(0.5, 0.25, 0.75))
  expect_identical(placed$edge, "x")
  expect_equal(placed$centre[2:3], c(5, 15))
  count <- function(type) {
    made <- pore_profiles(tube, type, bins = c(4, 1, 5), r_max = 10, along = "z", framework_type = 2)
    lapply(made, function(profile) profile$number * profile$volume)
  }
  expect_equal(count(1)$radial, c(10, 0, 0, 0))
  expect_equal(count(2)$radial, c(0, 0, 120, 0))
  expect_equal(count(1)$axial, rep(2, 5))
  expect_length(count(1)$azimuthal, 1)
  found <- host_guest(tube, guest_type = 1, framework_type = 2, cutoff = 6.5)
  expect_identical(found$guests$guest, 1:10)
  expect_equal(found$guests$distance, rep(6, 10))
  expect_true(all(found$guests$nearest > 10))
  expect_identical(unname(found$contacts[, "2"]), rep(36L, 10))
  none <- host_guest(tube, guest_type = 1, framework_type = 7)
  expect_true(all(is.na(none$guests$nearest)) && all(is.na(none$guests$distance)))
})

test_that("molecules are put together across the boundary", {
  set.seed(3)
  edge <- 15
  mass <- c(16, 1, 2)
  charge <- c(-0.8, 0.3, 0.5)
  middle <- matrix(runif(36, 0, edge), ncol = 3)
  part <- array(runif(108, -0.8, 0.8), c(3, 3, 12))
  xyz <- do.call(rbind, lapply(1:12, function(m) sweep(part[, , m], 2, middle[m, ], "+"))) %% edge
  ids <- rep(50L - 1:12, each = 3)
  frame <- dseams_frame(xyz, edge, molecules = ids)
  centres <- molecule_centres(frame, masses = rep(mass, 12))
  m <- 50L - centres$molecule
  want <- middle[m, ] + t(vapply(m, function(k) colSums(mass * part[, , k]) / sum(mass), double(3)))
  expect_lt(max(abs(shortest(as.matrix(centres[c("x", "y", "z")]) - want, edge))), 1e-9)
  dipoles <- molecule_dipoles(frame, charges = rep(charge, 12))
  want <- t(vapply(50L - dipoles$molecule, function(k) colSums(charge * part[, , k]), double(3)))
  got <- as.matrix(dipoles[c("x", "y", "z")])
  expect_equal(unname(got), want, tolerance = 1e-9)
  expect_equal(unname(as.matrix(dipoles[c("ux", "uy", "uz")])), unname(got / sqrt(rowSums(got^2))))
  expect_identical(nrow(molecule_centres(frame, molecules = 1L)), 1L)
  expect_error(molecule_centres(frame, masses = 1), "one number for each atom")
})

test_that("a water across the boundary has its directions", {
  first <- c(-0.6, 0.7, 0.1)
  second <- c(0.5, 0.8, -0.2)
  oxygen <- c(0.2, 9.8, 5)
  water <- dseams_frame(rbind(oxygen, oxygen + first, oxygen + second) %% 10, 10,
                        types = c(1, 2, 2), molecules = 4)
  found <- water_vectors(water)
  expect_identical(found$molecule, 4L)
  expect_equal(unname(found$oh_mid[1, ]), (first + second) / 2)
  expect_equal(unname(found$hh[1, ]), second - first)
  expect_equal(sum(found$bisector^2), 1)
  expect_equal(sum(found$hh_unit^2), 1)
})

test_that("orientation_order takes the cosine and its second polynomial", {
  vectors <- gas(30, 2) - 1
  axis <- c(1, -2, 0.5)
  cosine <- as.vector(vectors %*% axis) / sqrt(rowSums(vectors^2) * sum(axis^2))
  found <- orientation_order(vectors, axis)
  expect_equal(found$cos_theta, cosine)
  expect_equal(found$p2, 1.5 * cosine^2 - 0.5)
  expect_equal(attr(found, "mean"), c(p1 = mean(cosine), p2 = mean(1.5 * cosine^2 - 0.5)))
})

test_that("a straight walk has an exponent of two, whatever holds the frames", {
  start <- gas(6, 9)
  step <- gas(6, 2) - 1
  walk <- vapply(0:20, function(k) start + k * step, start)
  msd <- mean_squared_displacement(walk %% 9, cell = 9, dt = 0.5)
  lag <- 0:20
  expect_equal(msd$time, lag / 2)
  expect_equal(msd$total, lag^2 * mean(rowSums(step^2)))
  expect_equal(msd$axial, lag^2 * mean(step[, 3]^2))
  expect_equal(msd$lateral, lag^2 * mean(rowSums(step[, 1:2]^2)))
  expect_equal(msd$origins, 21 - lag)
  expect_equal(diffusion(msd)[["exponent"]], 2, tolerance = 1e-6)
  frames <- lapply(1:21, function(k) dseams_frame(walk[, , k] %% 9, 9))
  expect_equal(mean_squared_displacement(frames, dt = 0.5), msd, ignore_attr = "accumulator")
  whole <- mean_squared_displacement(walk, dt = 0.5)
  expect_equal(whole$total, msd$total)
  cells <- rep(list(9), 21)
  expect_equal(mean_squared_displacement(walk %% 9, cell = cells, dt = 0.5)$total, msd$total)
  expect_error(diffusion(as.data.frame(lapply(msd, identity))), "cannot be fitted")
  expect_error(mean_squared_displacement(list()), "no frame")
  expect_error(mean_squared_displacement(walk[, , 1]), "array of atoms")
})

test_that("a trajectory on disk is read frame by frame", {
  start <- gas(5, 9)
  step <- gas(5, 1) - 0.5
  path <- tempfile(fileext = ".lammpstrj")
  on.exit(unlink(path))
  write <- function(k) {
    xyz <- (start + k * step) %% 9
    c("ITEM: TIMESTEP", k, "ITEM: NUMBER OF ATOMS", nrow(xyz), "ITEM: BOX BOUNDS pp pp pp",
      rep("0 9", 3), "ITEM: ATOMS id type x y z",
      sprintf("%d 1 %.15g %.15g %.15g", seq_len(nrow(xyz)), xyz[, 1], xyz[, 2], xyz[, 3]))
  }
  writeLines(unlist(lapply(0:9, write)), path)
  msd <- mean_squared_displacement(path)
  expect_equal(msd$total, (0:9)^2 * mean(rowSums(step^2)), tolerance = 1e-8)
})

test_that("a steady turn is a cosine", {
  angle <- (0:59) * pi / 20
  vectors <- vapply(angle, function(a) rbind(3 * c(cos(a), sin(a), 0), c(0, sin(a), cos(a))),
                    matrix(0, 2, 3))
  turn <- reorientation(vectors, max_lag = 20)
  expect_equal(turn$c1, cos(angle[1:21]))
  expect_equal(turn$c2, 1.5 * cos(angle[1:21])^2 - 0.5)
  times <- relaxation_times(turn)
  # Up to the first zero, at ten lags.
  expect_equal(times["c1", "integral"], sum(cos(angle[2:10])) + 0.5)
  waters <- lapply(1:3, function(k) {
    read_frame(dseams_example("exampleTraj.lammpstrj"), type = -1L)
  })
  still <- reorientation(waters, vectors = function(frame) {
    water_vectors(frame, oxygen_type = 2L, hydrogen_type = 1L)$bisector
  })
  expect_equal(still$c1, rep(1, 3))
})

test_that("paths are whole across the boundary", {
  start <- rbind(c(1, 7.5, 4), c(1.9, 7.9, 4), c(6, 2, 0.2), c(6, 2.3, 7.3))
  step <- rbind(c(1.3, 0.9, -1.1), c(1.3, 0.9, -1.1), c(-0.7, 1.2, 0.6), c(-0.7, 1.2, 0.6))
  walk <- vapply(0:11, function(k) start + k * step, start)
  whole <- unwrap_positions(walk %% 8, 8)
  expect_equal(whole - c(whole[, , 1]), walk - c(walk[, , 1]))
  expect_equal(unwrap_positions(walk %% 8, rep(list(8), 12)), whole)
  found <- unwrap_centres(walk %% 8, 8, molecules = c(3, 3, 9, 9))
  expect_identical(found$molecule, c(3L, 9L))
  expect_equal(found$centres[, , 12] - found$centres[, , 1], 11 * step[c(1, 3), ])
  expect_error(unwrap_positions(walk, rep(list(8), 5)))
})

test_that("the weight of a bond follows its formula", {
  weight <- rational_switch()
  r <- seq(2.8, 4.1, length.out = 27)
  u <- pmin(pmax((r - 3.5) / 0.5, 0), 1)
  want <- ifelse(r > 3, 1 / (1 + ((r - 3) / 0.5)^6), 1) * (1 - u^3 * (10 - 15 * u + 6 * u^2))
  expect_equal(weight(r), want)
  slope <- (weight(r + 1e-5) - weight(r - 1e-5)) / 2e-5
  expect_equal(attr(weight(r, slope = TRUE), "gradient"), slope, tolerance = 1e-5)
  expect_identical(weight(c(2, NA)), c(1, NA))
  expect_error(rational_switch(r0 = -1))
  expect_output(print(weight), "zero from 4")
})

test_that("collective variables have the gradient of their value", {
  xyz <- hexagon(0.9)
  frame <- dseams_frame(xyz, 30)
  cv <- collective_variables()
  expect_true(cv_needs_rebuild(cv, frame))
  cv_rebuild(cv, frame)
  expect_false(cv_needs_rebuild(cv, frame))
  expect_equal(cv_topology(cv)[c("bonds", "rings")], c(bonds = 6, rings = 1))
  count <- cv_value(cv, frame, "ring_count", 6, gradient = TRUE)
  expect_true(count > 0 && count < 1)
  slope <- matrix(vapply(1:18, function(k) {
    at <- function(h) {
      moved <- xyz
      moved[k] <- moved[k] + h
      set_positions(frame, moved)
      cv_value(cv, frame, "ring_count", 6)
    }
    (at(1e-5) - at(-1e-5)) / 2e-5
  }, 0), ncol = 3)
  expect_equal(unname(attr(count, "gradient")), slope, tolerance = 1e-5)
  set_positions(frame, xyz)
  size <- mean(rowSums(sweep(xyz, 2, colMeans(xyz))^2))
  expect_equal(cv_value(cv, frame, "gyration_rg2"), size)

  ringed <- cv_add_state(cv, cv_above("ring_count", 0.5, 0.1, arg = 6))
  compact <- cv_add_state(cv, cv_below("gyration_rg2", 9, 1))
  both <- cv_add_state(cv, cv_above("state", arg = ringed), cv_above("state", arg = compact))
  expect_identical(c(ringed, compact, both), 1:3)
  chi <- cv_states(cv, frame, gradient = TRUE)
  rises <- stats::plogis((as.numeric(count) - 0.5) / 0.1)
  falls <- stats::plogis((9 - size) / 1)
  expect_equal(as.vector(chi), c(rises, falls, rises * falls))
  expect_identical(dim(attr(chi, "gradient")), c(6L, 3L, 3L))
  expect_equal(attr(chi, "gradient")[, , 1], unname(attr(count, "gradient")) * rises * (1 - rises) / 0.1)
  expect_equal(cv_value(cv, frame, "state", both), chi[3])

  expect_error(cv_value(cv, frame, "state"), "by its number")
  expect_error(cv_value(cv, frame, "rings"))
  expect_error(cv_add_state(cv), "at least one step")
  expect_error(cv_rebuild(cv, frame, atoms = integer()), "at least one atom")
  xyz[2, 1] <- xyz[2, 1] - 1
  set_positions(frame, xyz)
  expect_true(cv_needs_rebuild(cv, frame))
  expect_error(cv_value(cv, frame, "ring_count", 6))
  expect_error(collective_variables(max_ring = 2))
})

test_that("a quench is compared with the frame", {
  ice <- read_frame(dseams_example("ice1h.lammpstrj"), type = -1L)
  same <- quenched_census(ice, positions(ice))
  expect_identical(unname(same$changed), c(0L, 0L, 0L))
  expect_identical(same$atoms$before, chill_plus(ice)$name)
  expect_identical(same$rings$before[same$rings$size == 6L], 256L)
  set.seed(5)
  shaken <- quenched_census(ice, function(xyz) xyz + rnorm(length(xyz), sd = 0.4))
  expect_gt(shaken$changed[["atoms"]], 0)
  expect_error(quenched_census(ice, positions(ice)[-1, ]), "one row for each atom")
})

test_that("the shims survive forced collections", {
  xyz <- gas(20, 12)
  frame <- dseams_frame(xyz, 12, types = rep_len(1:2, 20), molecules = rep(1:5, each = 4))
  cv <- cv_rebuild(collective_variables(), frame)
  on.exit(gctorture(FALSE))
  gctorture(TRUE)
  a <- molecule_dipoles(frame)
  b <- host_guest(frame, 1)
  c <- pore_profiles(frame, bins = c(3L, 3L, 3L))
  d <- voronoi_cells(frame)
  e <- cv_value(cv, frame, "gyration_rg2", gradient = TRUE)
  f <- mean_squared_displacement(array(xyz, c(20, 3, 1)), cell = 12)
  gctorture(FALSE)
  expect_identical(nrow(a), 5L)
  expect_identical(nrow(b$guests), 10L)
  expect_identical(nrow(c$axial), 3L)
  expect_equal(sum(d$cells$volume), 12^3)
  expect_identical(dim(attr(e, "gradient")), c(20L, 3L))
  expect_equal(f$total, 0)
})
