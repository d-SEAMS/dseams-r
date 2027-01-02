# Copyright (c) d-SEAMS developers

#' Density along a line
#'
#' @param frame A `dseams_frame`.
#' @param type Type to count. 0 is every atom.
#' @param bins Number of bins.
#' @param along Edge of the cell, `"x"`, `"y"` or `"z"`, or a direction as
#'   three numbers.
#' @param origin Place of the first bin, as a fraction of the cell.
#' @param masses `NULL`, or one mass for each atom.
#' @return A data frame with one row for each bin: the `coordinate` of its
#'   middle as a fraction of the cell, the `number` of atoms and the `mass`
#'   in each cubic angstrom, and its `volume`. Without `masses` every atom has
#'   mass one.
#' @examples
#' ice <- read_frame(dseams_example("ice1h.lammpstrj"), type = -1L)
#' layers <- density_profile(ice, bins = 40L)
#' sum(layers$number * layers$volume)
#' @export
density_profile <- function(frame, type = 0L, bins = 100L, along = "z",
                            origin = 0, masses = NULL) {
  sys <- .sys(frame)
  line <- .line(along)
  out <- .Call(.capi[["seams_r_density_line"]], sys, as.integer(type),
               as.integer(bins), max(line$axis, 0L), line$direction,
               as.double(origin),
               .weights(masses, seams_system_count(sys), "masses"))
  names(out) <- c("coordinate", "number", "mass", "volume")
  as.data.frame(out)
}

#' Axis and centre of a pore
#'
#' @param frame A `dseams_frame`.
#' @param along Edge of the cell, `"x"`, `"y"` or `"z"`, or a direction
#'   parallel to one of them. `NULL` takes the longest edge.
#' @param centre Place of the axis in fractional coordinates. `NULL` takes the
#'   periodic centroid of the framework.
#' @param framework_type Type of the wall. 0 is every atom.
#' @return A list: the unit vector `axis`, a point `centre` on it in angstrom,
#'   the same point as `fractional_centre`, and the name of the `edge`.
#' @examples
#' angle <- 2 * pi * (0:11) / 12
#' ring <- cbind(10 + 6 * cos(angle), 10 + 6 * sin(angle), 5)
#' pore_frame(dseams_frame(ring, cell = c(20, 20, 30)))$centre
#' @export
pore_frame <- function(frame, along = NULL, centre = NULL,
                       framework_type = 0L) {
  line <- .line(along)
  out <- .Call(.capi[["seams_r_pore_frame"]], .sys(frame),
               as.integer(framework_type), line$axis, line$direction,
               .three(centre, "centre"))
  names(out) <- c("axis", "centre", "fractional_centre", "edge")
  out$edge <- c("x", "y", "z")[out$edge + 1L]
  out
}

#' Density around and along a pore
#'
#' The volume of a bin counts only the part inside the cell, so the density
#' stays right up to its corners.
#'
#' @inheritParams density_profile
#' @inheritParams pore_frame
#' @param bins Numbers of radial, azimuthal and axial bins.
#' @param r_max Outer radius in angstrom. 0 covers the whole face.
#' @return A list of the data frames `radial`, `azimuthal` and `axial`, with
#'   the columns of [density_profile()]. Their `coordinate` is the distance
#'   from the axis in angstrom, the angle about it from -pi to pi, and the
#'   fraction of the cell along it.
#' @examples
#' angle <- 2 * pi * (0:11) / 12
#' ring <- cbind(10 + 6 * cos(angle), 10 + 6 * sin(angle), 5)
#' tube <- dseams_frame(ring, cell = c(20, 20, 30))
#' shells <- pore_profiles(tube, bins = c(4L, 1L, 1L), r_max = 10)$radial
#' round(shells$number * shells$volume)
#' @export
pore_profiles <- function(frame, type = 0L, bins = c(50L, 36L, 50L), r_max = 0,
                          along = NULL, centre = NULL, framework_type = 0L,
                          origin = 0, masses = NULL) {
  sys <- .sys(frame)
  line <- .line(along)
  out <- .Call(.capi[["seams_r_pore_profiles"]], sys, as.integer(type),
               as.integer(bins), as.double(r_max), line$axis, line$direction,
               .three(centre, "centre"), as.integer(framework_type),
               as.double(origin),
               .weights(masses, seams_system_count(sys), "masses"))
  profile <- function(columns) {
    names(columns) <- c("coordinate", "number", "mass", "volume")
    as.data.frame(columns)
  }
  list(radial = profile(out[1:4]), azimuthal = profile(out[5:8]),
       axial = profile(out[9:12]))
}

#' Contacts of guests with a framework
#'
#' @param frame A `dseams_frame`.
#' @param guest_type Type of the guests.
#' @param framework_type Type of the framework. 0 is every type but that of
#'   the guests.
#' @param cutoff Distance of a contact in angstrom.
#' @return A list. `guests` is a data frame with the atom `guest`, the
#'   `nearest` atom of the framework and its `distance` in angstrom, which are
#'   `NA` without a framework. `contacts` is a matrix with one row for each
#'   guest and one column for each type of the framework.
#' @examples
#' place <- rbind(c(1, 1, 1), c(3, 1, 1), c(1, 9, 1))
#' found <- host_guest(dseams_frame(place, 10, types = c(9, 4, 5)),
#'                     guest_type = 9L, cutoff = 2.5)
#' found$guests
#' found$contacts
#' @export
host_guest <- function(frame, guest_type, framework_type = 0L, cutoff = 5) {
  out <- .Call(.capi[["seams_r_host_guest"]], .sys(frame),
               as.integer(guest_type), as.integer(framework_type),
               as.double(cutoff))
  list(
    guests = data.frame(guest = out[[1]], nearest = out[[2]], distance = out[[3]]),
    contacts = structure(out[[5]], dimnames = list(guest = out[[1]], type = out[[4]]))
  )
}
