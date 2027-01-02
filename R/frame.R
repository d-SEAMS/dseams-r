# Copyright (c) d-SEAMS developers
# Frames made from R vectors, and the C API handle behind a frame.

#' Make a frame from positions and a cell
#'
#' The result goes wherever the result of [read_frame()] goes.
#'
#' @param positions Numeric matrix or data frame with one row for each atom
#'   and three columns, in angstrom.
#' @param cell The periodic cell in one of four forms: the edge of a cube,
#'   three edges, a matrix with one cell vector in each row, or the nine
#'   numbers `c(ox, oy, oz, lx, ly, lz, xy, xz, yz)` of LAMMPS. The first
#'   vector of a matrix lies along x and the second in the xy plane.
#' @param types,ids,molecules Optional integers, one for each atom. Types
#'   are 1 and ids count from 1 unless they are given.
#' @param frame A `dseams_frame`.
#' @param x A `dseams_frame`, for `as.data.frame()`.
#' @param row.names,optional,... Ignored.
#' @return `dseams_frame()` returns an object of class `dseams_frame`.
#'   `set_positions()` moves the atoms of that frame, keeps their types and
#'   ids, and returns the frame, invisibly. `as.data.frame()` returns the
#'   columns `atom`, `id`, `type`, `molecule`, `x`, `y` and `z`.
#' @examples
#' water <- data.frame(x = c(5, 5.8, 4.4), y = c(5, 5.6, 5.7), z = 5)
#' frame <- dseams_frame(water, cell = 20, types = c(1, 2, 2), molecules = 1)
#' as.data.frame(frame)
#' set_positions(frame, positions(frame) + 1)
#' positions(frame)[1, ]
#' @export
dseams_frame <- function(positions, cell, types = NULL, ids = NULL,
                         molecules = NULL) {
  xyz <- .xyz(positions)
  box <- .box9(cell)
  n <- nrow(xyz)
  types <- .per_atom(types, n, "types")
  ids <- .per_atom(ids, n, "ids")
  molecules <- .per_atom(molecules, n, "molecules")
  sys <- seams_system_new()
  seams_system_set_atoms(sys, xyz, box, types, ids)
  if (!is.null(molecules)) {
    seams_system_set_molecules(sys, molecules)
  }
  .frame(frame_from_arrays_(xyz, box, types, ids, molecules), NULL, 1L, -1L, sys)
}

#' @rdname dseams_frame
#' @export
set_positions <- function(frame, positions, cell = NULL) {
  stopifnot(inherits(frame, "dseams_frame"))
  xyz <- .xyz(positions)
  sys <- .sys(frame)
  seams_system_set_positions(sys, xyz, if (!is.null(cell)) .box9(cell))
  frame_set_positions_(frame$ptr, xyz, unname(seams_system_box(sys)))
  invisible(frame)
}

#' @rdname dseams_frame
#' @export
as.data.frame.dseams_frame <- function(x, row.names = NULL, optional = FALSE,
                                       ...) {
  sys <- .sys(x)
  data.frame(
    atom = seq_len(seams_system_count(sys)), id = seams_system_ids(sys),
    type = seams_system_types(sys), molecule = seams_system_molecules(sys),
    seams_system_positions(sys)
  )
}

# ptr is the handle of libseams_lang. The environment holds that of libseams,
# which a frame from a file makes when an analysis first asks for it.
.frame <- function(ptr, path, frame, type, sys = NULL) {
  handle <- new.env(parent = emptyenv())
  handle$sys <- sys
  structure(
    list(ptr = ptr, path = path, frame = frame, type = type, handle = handle),
    class = "dseams_frame"
  )
}

# The dseams_system behind a frame, or the system itself.
.sys <- function(x) {
  if (inherits(x, "dseams_system")) {
    return(x)
  }
  if (!inherits(x, "dseams_frame")) {
    stop("expected a frame from read_frame() or dseams_frame()", call. = FALSE)
  }
  if (is.null(x$handle$sys)) {
    sys <- seams_system_new()
    seams_system_read(sys, x$path, x$frame, x$type)
    x$handle$sys <- sys
  }
  x$handle$sys
}

.xyz <- function(positions, what = "positions") {
  xyz <- unname(as.matrix(positions))
  if (!is.numeric(xyz) || ncol(xyz) != 3L) {
    stop(what, " must have three numeric columns", call. = FALSE)
  }
  storage.mode(xyz) <- "double"
  xyz
}

.box9 <- function(cell) {
  if (is.matrix(cell)) {
    if (!identical(dim(cell), c(3L, 3L)) || any(cell[upper.tri(cell)] != 0)) {
      stop("a cell matrix has one vector in each row, the first along x and ",
           "the second in the xy plane", call. = FALSE)
    }
    cell <- c(0, 0, 0, diag(cell), cell[2, 1], cell[3, 1], cell[3, 2])
  }
  cell <- as.double(cell)
  switch(as.character(length(cell)),
    "1" = c(0, 0, 0, rep(cell, 3), 0, 0, 0),
    "3" = c(0, 0, 0, cell, 0, 0, 0),
    "9" = cell,
    stop("cell must be an edge, three edges, a 3 x 3 matrix or nine numbers",
         call. = FALSE)
  )
}

# One integer for each atom. One number stands for all of them.
.per_atom <- function(x, n, what) {
  if (is.null(x)) {
    return(NULL)
  }
  if (length(x) == 1L) {
    x <- rep(x, n)
  }
  if (length(x) != n) {
    stop(what, " must have one number for each atom", call. = FALSE)
  }
  as.integer(x)
}

# One number for each atom, as masses or charges.
.weights <- function(x, n, what) {
  if (is.null(x)) {
    return(NULL)
  }
  if (length(x) != n) {
    stop(what, " must have one number for each atom", call. = FALSE)
  }
  as.double(x)
}

.atoms <- function(x) if (!is.null(x)) as.integer(x)

.graph <- function(graph) {
  match(match.arg(graph, c("cutoff", "mutual")), c("cutoff", "mutual")) - 1L
}

# An edge of the cell by name, or a direction. axis counts from zero, and -1
# stands for the longest edge.
.line <- function(along) {
  if (is.null(along)) {
    return(list(axis = -1L, direction = NULL))
  }
  if (is.character(along)) {
    along <- match.arg(along, c("x", "y", "z"))
    return(list(axis = match(along, c("x", "y", "z")) - 1L, direction = NULL))
  }
  list(axis = -1L, direction = .three(along, "along"))
}

.three <- function(x, what) {
  if (is.null(x)) {
    return(NULL)
  }
  if (!is.numeric(x) || length(x) != 3L) {
    stop(what, " must be three numbers", call. = FALSE)
  }
  as.double(x)
}
