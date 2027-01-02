# Copyright (c) d-SEAMS developers
# Analyses of many frames. Each of them reads one frame at a time, so the
# frames of a file never lie in memory together.

#' Mean-squared displacement and diffusion
#'
#' Every step is the nearest image of the one before, so the positions may be
#' wrapped into the cell. No atom may move by more than half the cell between
#' two saved frames.
#'
#' @param x The frames: the path of a trajectory, a list of `dseams_frame`
#'   objects, or an array of atoms, three coordinates and frames.
#' @param cell Cell of an array, as for [dseams_frame()], or a list with one
#'   for each frame. `NULL` takes the positions of an array as whole paths.
#' @param dt Time from one frame to the next.
#' @param max_lag Longest lag in frames. `NULL` keeps every lag.
#' @param stride Frames from one time origin to the next.
#' @param along Direction that splits the displacement, `"x"`, `"y"` or
#'   `"z"`, or three numbers.
#' @param type Atoms to read from a path, as for [read_frame()].
#' @param msd Result of `mean_squared_displacement()`.
#' @param window First and last time of the fit. `c(0, 0)` takes a tenth to a
#'   half of the curve.
#' @return `mean_squared_displacement()` returns a data frame with the `time`,
#'   the `total` displacement, its part `axial` along the direction and
#'   `lateral` across it, in square angstrom, and the number of time
#'   `origins`. `diffusion()` returns the coefficients `total`, `axial` and
#'   `lateral` in square angstrom for each unit of time, and the `exponent` of
#'   time. The coefficients have a meaning where the exponent is near one.
#' @examples
#' # A walk with steps from -0.5 to 0.5 has the coefficient 1/24.
#' set.seed(1)
#' steps <- array(runif(300 * 3 * 200, -0.5, 0.5), c(300, 3, 200))
#' walk <- aperm(apply(steps, 1:2, cumsum), c(2, 3, 1))
#' msd <- mean_squared_displacement(walk %% 20, cell = 20, max_lag = 50L)
#' round(24 * diffusion(msd, window = c(5, 50))[["total"]], 1)
#' @export
mean_squared_displacement <- function(x, cell = NULL, dt = 1, max_lag = NULL,
                                      stride = 1L, along = "z", type = -1L) {
  axis <- .line(along)
  axis <- if (is.null(axis$direction)) as.double(0:2 == axis$axis) else axis$direction
  msd <- NULL
  .each_frame(x, cell, type, function(frame, xyz, box) {
    if (is.null(msd)) {
      msd <<- .Call(.capi[["seams_r_msd_new"]], nrow(xyz), .lag(max_lag),
                    as.integer(stride), as.double(dt), axis)
    }
    .Call(.capi[["seams_r_msd_push"]], msd, xyz, box)
  })
  out <- .Call(.capi[["seams_r_msd_curve"]], msd)
  names(out) <- c("time", "total", "axial", "lateral", "origins")
  structure(as.data.frame(out), accumulator = msd)
}

#' @rdname mean_squared_displacement
#' @export
diffusion <- function(msd, window = c(0, 0)) {
  window <- .window(window)
  out <- .Call(.capi[["seams_r_msd_fit"]], .accumulator(msd), window[1], window[2])
  stats::setNames(out, c("total", "axial", "lateral", "exponent"))
}

#' Decay of molecular directions
#'
#' @inheritParams mean_squared_displacement
#' @param x The frames: an array of vectors, three coordinates and frames, or a
#'   path or a list of frames together with `vectors`.
#' @param vectors A function that takes a `dseams_frame` and returns a matrix
#'   with one vector in each row, such as
#'   `function(frame) water_vectors(frame)$bisector`.
#' @param turn Result of `reorientation()`.
#' @param window First and last time of the fit. `c(0, 0)` takes the curve as
#'   far as it stays above zero.
#' @return `reorientation()` returns a data frame with the `time`, the mean
#'   cosine `c1` of the angle turned by, its second Legendre polynomial `c2`,
#'   which infrared and NMR experiments see, and the number of time `origins`.
#'   `relaxation_times()` returns the `integral` of each of the two up to where
#'   it first reaches zero, and the decay time `exponential` of one exponential
#'   through it, which is `NaN` for a curve that does not decay.
#' @examples
#' # A direction that turns by nine degrees in every frame.
#' angle <- (0:59) * pi / 20
#' turn <- reorientation(array(rbind(cos(angle), sin(angle), 0), c(1, 3, 60)),
#'                       max_lag = 20L)
#' round(turn$c1[c(1, 11, 21)], 3)
#' @export
reorientation <- function(x, vectors = NULL, dt = 1, max_lag = NULL,
                          stride = 1L, type = -1L) {
  turn <- NULL
  .each_frame(x, NULL, type, function(frame, xyz, box) {
    u <- if (is.null(vectors)) xyz else .xyz(vectors(frame), "vectors")
    if (is.null(turn)) {
      turn <<- .Call(.capi[["seams_r_reorient_new"]], nrow(u), .lag(max_lag),
                     as.integer(stride), as.double(dt))
    }
    .Call(.capi[["seams_r_reorient_push"]], turn, u)
  })
  out <- .Call(.capi[["seams_r_reorient_curve"]], turn)
  names(out) <- c("time", "c1", "c2", "origins")
  structure(as.data.frame(out), accumulator = turn)
}

#' @rdname reorientation
#' @export
relaxation_times <- function(turn, window = c(0, 0)) {
  window <- .window(window)
  out <- .Call(.capi[["seams_r_reorient_fit"]], .accumulator(turn), window[1],
               window[2])
  data.frame(integral = out[c(1, 3)], exponential = out[c(2, 4)],
             row.names = c("c1", "c2"))
}

#' Whole paths across the boundaries of the cell
#'
#' @param x Array of atoms, three coordinates and frames.
#' @param cell The cell, as for [dseams_frame()], or a list with one for each
#'   frame.
#' @param molecules Number of the molecule of each atom.
#' @param masses `NULL`, or one mass for each atom.
#' @return `unwrap_positions()` returns the array with every atom on one path.
#'   `unwrap_centres()` returns a list: the `molecule` numbers, and the array
#'   `centres` of molecules, three coordinates and frames.
#' @examples
#' walk <- array(c(9, 1, 1, 9.9, 1, 1, 0.8, 1, 1), c(1, 3, 3))
#' unwrap_positions(walk, cell = 10)[1, 1, ]
#' @export
unwrap_positions <- function(x, cell) {
  .Call(.capi[["seams_r_unwrap"]], .trajectory(x), .boxes(cell))
}

#' @rdname unwrap_positions
#' @export
unwrap_centres <- function(x, cell, molecules, masses = NULL) {
  x <- .trajectory(x)
  n <- dim(x)[1]
  out <- .Call(.capi[["seams_r_unwrap_centres"]], x, .boxes(cell),
               .per_atom(molecules, n, "molecules"), .weights(masses, n, "masses"))
  stats::setNames(out, c("molecule", "centres"))
}

# Calls visit(frame, positions, cell) for each frame of a path, a list or an
# array. frame is NULL for an array.
.each_frame <- function(x, cell, type, visit) {
  if (is.character(x)) {
    for (i in seq_len(nframes(x))) {
      .visit(read_frame(x, i, type), visit)
    }
  } else if (is.list(x)) {
    if (!length(x)) {
      stop("the list has no frame", call. = FALSE)
    }
    for (frame in x) {
      .visit(frame, visit)
    }
  } else {
    x <- .trajectory(x)
    boxes <- if (!is.null(cell)) .boxes(cell)
    for (i in seq_len(dim(x)[3])) {
      box <- if (!is.null(boxes)) boxes[, if (ncol(boxes) == 1L) 1L else i]
      visit(NULL, matrix(x[, , i], ncol = 3L), box)
    }
  }
}

.visit <- function(frame, visit) {
  sys <- .sys(frame)
  visit(frame, unname(seams_system_positions(sys)), unname(seams_system_box(sys)))
}

.trajectory <- function(x) {
  if (!is.numeric(x) || length(dim(x)) != 3L || dim(x)[2] != 3L || !length(x)) {
    stop("expected an array of atoms, three coordinates and frames", call. = FALSE)
  }
  storage.mode(x) <- "double"
  x
}

# One column of nine numbers for each cell.
.boxes <- function(cell) {
  if (is.list(cell)) vapply(cell, .box9, double(9)) else matrix(.box9(cell), ncol = 1L)
}

.lag <- function(max_lag) if (is.null(max_lag)) 0L else as.integer(max_lag)

.window <- function(window) {
  if (!is.numeric(window) || length(window) != 2L) {
    stop("window must be a first and a last time", call. = FALSE)
  }
  as.double(window)
}

.accumulator <- function(x) {
  held <- attr(x, "accumulator")
  if (is.null(held)) {
    stop("the curve has lost its frames, so it cannot be fitted", call. = FALSE)
  }
  held
}
