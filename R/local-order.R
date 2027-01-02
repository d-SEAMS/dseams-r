# Copyright (c) d-SEAMS developers

#' Tetrahedral order of Errington and Debenedetti
#'
#' One for a perfect tetrahedron, and zero on average for an ideal gas.
#'
#' @param frame A `dseams_frame`.
#' @param cutoff `NULL` takes the four nearest partners of each atom. A
#'   number, in angstrom, takes every partner up to that distance.
#' @param centres Atoms to evaluate, counted from 1. `NULL` is every atom.
#' @param partners Atoms that may be in a shell. `NULL` is every atom.
#' @return A number for each centre. A centre with fewer than four partners
#'   has `NaN`.
#' @references Errington, J. R. and Debenedetti, P. G. (2001). Relationship
#'   between structural order and the anomalies of liquid water. *Nature*
#'   409, 318-321. \doi{10.1038/35053024}
#' @examples
#' ice <- read_frame(dseams_example("ice1h.lammpstrj"), type = -1L)
#' mean(tetrahedral_order(ice))
#' @export
tetrahedral_order <- function(frame, cutoff = NULL, centres = NULL,
                              partners = NULL) {
  .Call(.capi[["seams_r_local_order"]], .sys(frame), .atoms(centres),
        .atoms(partners), if (!is.null(cutoff)) as.double(cutoff), FALSE)
}

#' Local structure index
#'
#' The variance of the gaps between the distances of neighbouring partners, up
#' to the first partner past the cutoff. It is large where a gap lies between
#' the first and the second shell, as in ice.
#'
#' @inheritParams tetrahedral_order
#' @param cutoff Radius of the shell in angstrom.
#' @return A number for each centre, in square angstrom. A centre with no
#'   partner inside the cutoff, or none past it, has `NaN`.
#' @references Shiratani, E. and Sasai, M. (1996). Growth and collapse of
#'   structural patterns in the hydrogen bond network in liquid water. *The
#'   Journal of Chemical Physics* 104, 7671-7680. \doi{10.1063/1.471475}
#' @examples
#' ice <- read_frame(dseams_example("ice1h.lammpstrj"), type = -1L)
#' mean(local_structure_index(ice))
#' @export
local_structure_index <- function(frame, cutoff = 3.7, centres = NULL,
                                  partners = NULL) {
  .Call(.capi[["seams_r_local_order"]], .sys(frame), .atoms(centres),
        .atoms(partners), as.double(cutoff), TRUE)
}

#' Voronoi cells
#'
#' The periodic cell of every atom. With `radii` the cells are radical: a
#' point belongs to the atom for which the squared distance less the squared
#' radius is least.
#'
#' @param frame A `dseams_frame` with a periodic cell.
#' @param radii `NULL`, or one radius for each atom in angstrom.
#' @return A list of two data frames. `cells` has `atom`, `volume`,
#'   `surface_area` and the number of `faces`. `faces` has one row for each
#'   face: its `atom`, the `neighbour` on the other side, the `area`, and the
#'   lattice image `a`, `b`, `c` of that neighbour.
#' @seealso [seams_voronoi()] also gives the vertices of every face.
#' @examples
#' frame <- dseams_frame(matrix(c(1, 1, 1), ncol = 3), cell = 3)
#' voronoi_cells(frame)
#' @export
voronoi_cells <- function(frame, radii = NULL) {
  made <- seams_voronoi(.sys(frame), radii = radii)
  faces <- diff(made$site_offsets)
  list(
    cells = data.frame(
      atom = seq_along(faces), volume = made$volumes,
      surface_area = made$surface_areas, faces = faces
    ),
    faces = data.frame(
      atom = rep(seq_along(faces), faces), neighbour = made$neighbours,
      area = made$face_areas, a = made$shifts[, 1], b = made$shifts[, 2],
      c = made$shifts[, 3]
    )
  )
}
