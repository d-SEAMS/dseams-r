# Copyright (c) d-SEAMS developers

#' Hydrogen bonds
#'
#' A bond needs an oxygen within `cutoff` of the donor, a hydrogen of the
#' donor within `dist` of that acceptor, and an angle at the acceptor between
#' donor and hydrogen of at most `angle`.
#'
#' @param frame A `dseams_frame` with oxygen and hydrogen.
#' @param oxygen_type,hydrogen_type Types of the atoms.
#' @param cutoff Largest distance of two oxygens in angstrom.
#' @param dist Largest distance of hydrogen and acceptor in angstrom.
#' @param angle Largest angle in degrees.
#' @return A data frame with one row for each bond: the atoms `donor`,
#'   `acceptor` and `hydrogen`, counted from 1, the `distance` of the oxygens
#'   and the `angle`.
#' @examples
#' water <- read_frame(dseams_example("exampleTraj.lammpstrj"), type = -1L)
#' bonds <- hydrogen_bonds(water, oxygen_type = 2L, hydrogen_type = 1L)
#' nrow(bonds) / 250
#' @export
hydrogen_bonds <- function(frame, oxygen_type = 1L, hydrogen_type = 2L,
                           cutoff = 3.5, dist = 2.42, angle = 30) {
  out <- .Call(.capi[["seams_r_hbond_edges"]], .sys(frame), as.double(cutoff),
               as.integer(oxygen_type), as.integer(hydrogen_type),
               as.double(dist), as.double(angle))
  names(out) <- c("donor", "acceptor", "hydrogen", "distance", "angle")
  as.data.frame(out)
}

#' Area that rings cover
#'
#' The projected area of every primitive ring on the three faces of the cell.
#'
#' @param frame A `dseams_frame`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param type Type to keep. 0 is every atom.
#' @param max_size Largest ring, from 3 to 6.
#' @return The areas on the `xy`, `xz` and `yz` faces in square angstrom.
#' @examples
#' angle <- 2 * pi * (0:5) / 6
#' hexagon <- cbind(15 + 2.75 * cos(angle), 15 + 2.75 * sin(angle), 15)
#' ring_coverage(dseams_frame(hexagon, cell = 30))
#' 3 * sqrt(3) / 2 * 2.75^2
#' @export
ring_coverage <- function(frame, cutoff = 3.5, type = 0L, max_size = 6L) {
  out <- .Call(.capi[["seams_r_coverage"]], .sys(frame), as.double(cutoff),
               as.integer(type), as.integer(max_size))
  stats::setNames(out, c("xy", "xz", "yz"))
}

#' Rings that cross the cell
#'
#' A ring that runs around the periodic cell cannot shrink to a point.
#'
#' @inheritParams ring_coverage
#' @param along Edge of the cell, `"x"`, `"y"` or `"z"`.
#' @param graph `"cutoff"` or `"mutual"`.
#' @param max_size Largest ring, from 3 to 12.
#' @return A data frame with one row for each ring: its `size`, the
#'   `winding`, which counts the cells that it crosses along that edge, with a
#'   sign for its sense, and `contractible`, which is `TRUE` for a ring that
#'   crosses none of the three edges.
#' @examples
#' chain <- dseams_frame(cbind(3 * (0:4), 15, 15), cell = c(15, 30, 30))
#' ring_winding(chain)
#' @export
ring_winding <- function(frame, along = "x", cutoff = 3.5, type = 0L,
                         graph = "cutoff", max_size = 6L) {
  out <- .Call(.capi[["seams_r_rings_winding"]], .sys(frame),
               as.double(cutoff), as.integer(type), .graph(graph),
               as.integer(max_size), .line(along)$axis)
  names(out) <- c("size", "winding", "contractible")
  as.data.frame(out)
}

#' Compare a frame with its quenched structure
#'
#' Runs CHILL+, the ring census and the hydrogen bonds on a frame and on the
#' same atoms after a quench, and counts what changed.
#'
#' @inheritParams hydrogen_bonds
#' @param quenched Positions after the quench, or a function that takes the
#'   positions of the frame and returns them.
#' @param cell Cell after the quench, as for [dseams_frame()]. `NULL` keeps
#'   the cell of the frame.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param type Type to keep. 0 is every atom.
#' @param graph `"cutoff"` or `"mutual"`.
#' @param max_size Largest ring, from 3 to 12.
#' @return A list. `atoms` has the CHILL+ names of every atom `before` and
#'   `after`. `rings` has the number of rings of each `size` before and after.
#'   `bonds` and `changed` are named integers: the hydrogen bonds before and
#'   after, and the numbers of `bonds`, `rings` and `atoms` that differ.
#' @examples
#' ice <- read_frame(dseams_example("ice1h.lammpstrj"), type = -1L)
#' found <- quenched_census(ice, function(xyz) xyz)
#' found$changed
#' @export
quenched_census <- function(frame, quenched, cell = NULL, cutoff = 3.5,
                            type = 0L, graph = "cutoff", max_size = 6L,
                            oxygen_type = 1L, hydrogen_type = 2L, dist = 2.42,
                            angle = 30) {
  sys <- .sys(frame)
  if (is.function(quenched)) {
    quenched <- quenched(seams_system_positions(sys))
  }
  out <- .Call(.capi[["seams_r_quenched"]], sys, .xyz(quenched, "quenched"),
               if (!is.null(cell)) .box9(cell),
               as.double(c(cutoff, type, .graph(graph), max_size, oxygen_type,
                           hydrogen_type, dist, angle)))
  labels <- vapply(0:8, seams_label_name, "")
  size <- seq_along(out[[5]]) - 1L
  list(
    atoms = data.frame(
      atom = seq_along(out[[1]]), before = labels[out[[1]] + 1L],
      after = labels[out[[2]] + 1L]
    ),
    rings = data.frame(size = size, before = out[[5]], after = out[[6]])[size > 2L, ],
    bonds = c(before = out[[7]][1], after = out[[7]][2]),
    changed = c(bonds = out[[7]][3], rings = out[[7]][4], atoms = out[[7]][5])
  )
}
