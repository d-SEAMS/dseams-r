# Copyright (c) d-SEAMS developers

#' Centres and dipoles of molecules
#'
#' The atoms of a molecule are put together across the boundaries of the cell
#' first.
#'
#' @param frame A `dseams_frame`.
#' @param masses `NULL` for the geometric centre, or one mass for each atom.
#' @param charges `NULL`, or one charge for each atom in units of the
#'   elementary charge.
#' @param molecules `NULL` for the molecules that the frame names, or the
#'   number of the molecule of each atom.
#' @return A data frame with one row for each `molecule`.
#'   `molecule_centres()` has the centre `x`, `y`, `z` in angstrom.
#'   `molecule_dipoles()` has the dipole `x`, `y`, `z` in elementary charges
#'   times angstrom, and its direction `ux`, `uy`, `uz`. Without `charges`
#'   the vector is the mean from the first atom of a molecule to the others.
#' @examples
#' # A water across the boundary of its cell.
#' water <- rbind(c(0.2, 5, 5), c(9.6, 5.7, 5), c(0.8, 5.7, 5))
#' frame <- dseams_frame(water, cell = 10, molecules = 1L)
#' molecule_centres(frame, masses = c(16, 1, 1))
#' molecule_dipoles(frame, charges = c(-0.8, 0.4, 0.4))
#' @export
molecule_centres <- function(frame, masses = NULL, molecules = NULL) {
  sys <- .sys(frame)
  n <- seams_system_count(sys)
  out <- .Call(.capi[["seams_r_molecule_centres"]], sys,
               .per_atom(molecules, n, "molecules"), .weights(masses, n, "masses"))
  data.frame(molecule = out[[1]], .columns(out[[2]], c("x", "y", "z")))
}

#' @rdname molecule_centres
#' @export
molecule_dipoles <- function(frame, charges = NULL, molecules = NULL) {
  sys <- .sys(frame)
  n <- seams_system_count(sys)
  out <- .Call(.capi[["seams_r_molecule_dipoles"]], sys,
               .per_atom(molecules, n, "molecules"), .weights(charges, n, "charges"))
  data.frame(
    molecule = out[[1]], .columns(out[[2]], c("x", "y", "z")),
    .columns(out[[3]], c("ux", "uy", "uz"))
  )
}

#' Directions of water molecules
#'
#' The hydrogens belong to the oxygen of the same molecule, or to the nearest
#' one in a frame without molecules.
#'
#' @param frame A `dseams_frame` with oxygen and hydrogen.
#' @param oxygen_type,hydrogen_type Types of the atoms.
#' @return A list with the `molecule` of each water and four matrices with one
#'   row for each: `oh_mid` from the oxygen to the middle of its hydrogens and
#'   `hh` from one hydrogen to the other, in angstrom, and the same two with
#'   length one as `bisector` and `hh_unit`.
#' @examples
#' water <- read_frame(dseams_example("exampleTraj.lammpstrj"), type = -1L)
#' found <- water_vectors(water, oxygen_type = 2L, hydrogen_type = 1L)
#' head(found$bisector, 3)
#' @export
water_vectors <- function(frame, oxygen_type = 1L, hydrogen_type = 2L) {
  out <- .Call(.capi[["seams_r_water_vectors"]], .sys(frame),
               as.integer(oxygen_type), as.integer(hydrogen_type))
  names(out) <- c("molecule", "oh_mid", "bisector", "hh", "hh_unit")
  out[-1] <- lapply(out[-1], .columns, c("x", "y", "z"))
  out
}

#' Alignment of vectors with an axis
#'
#' @param vectors Matrix with one vector in each row, as from
#'   [water_vectors()].
#' @param axis The axis as three numbers.
#' @return A data frame with the cosine `cos_theta` of the angle between each
#'   vector and the axis and its second Legendre polynomial `p2`. The
#'   attribute `mean` has the mean of both.
#' @examples
#' attr(orientation_order(diag(3), c(0, 0, 1)), "mean")
#' @export
orientation_order <- function(vectors, axis = c(0, 0, 1)) {
  out <- .Call(.capi[["seams_r_orientation_order"]], .xyz(vectors, "vectors"),
               .three(axis, "axis"))
  structure(data.frame(cos_theta = out[[1]], p2 = out[[2]]),
            mean = c(p1 = out[[3]][1], p2 = out[[3]][2]))
}

.columns <- function(m, names) {
  colnames(m) <- names
  m
}
