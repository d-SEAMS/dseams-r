# Copyright (c) d-SEAMS developers

#' Smooth weight of a bond
#'
#' The weight is one up to `d0`. Past it, with `x = (r - d0) / r0`, it is
#' `(1 - x^n) / (1 - x^m)`, and a factor between `d_on` and `d_max` takes it to
#' zero. The defaults suit the oxygens of water.
#'
#' @param r0 Length over which the weight falls, in angstrom.
#' @param d0 Distance up to which a bond counts in full.
#' @param n,m Exponents. `m = 0` stands for `2 * n`.
#' @param d_on,d_max Where the last factor begins and where it reaches zero.
#' @param x A switch, for `print()`.
#' @param ... Ignored.
#' @return A function of distances `r` that returns their weights. With
#'   `slope = TRUE` the attribute `gradient` has the derivative.
#' @examples
#' weight <- rational_switch()
#' weight(c(2.8, 3.4, 4))
#' curve(weight, 2.5, 4.5)
#' @export
rational_switch <- function(r0 = 0.5, d0 = 3, n = 6L, m = 0L, d_on = 3.5,
                            d_max = 4) {
  par <- as.double(c(r0, d0, n, m, d_on, d_max))
  weigh <- function(r, slope = FALSE) {
    out <- .Call(.capi[["seams_r_switch"]], as.double(r), par)
    if (slope) structure(out[[1]], gradient = out[[2]]) else out[[1]]
  }
  # A wrong number is an error here and not at the first use.
  weigh(d0)
  structure(weigh, par = par, class = c("dseams_switch", "function"))
}

#' @rdname rational_switch
#' @export
print.dseams_switch <- function(x, ...) {
  par <- attr(x, "par")
  cat("rational switch, one up to", par[2], "and zero from", par[6], "angstrom\n")
  invisible(x)
}

#' Smooth collective variables
#'
#' A bias or a path method needs a number that changes smoothly as a bond
#' breaks, and its gradient. [primitive_rings()] counts whole rings, so it jumps.
#'
#' `cv_rebuild()` lists the bonds and candidate rings of a frame. Until an atom
#' has moved by half of `skin`, the values from the same lists are those of a
#' fresh rebuild. `cv_needs_rebuild()` tells when that is over.
#'
#' | variable | what it measures | `arg` |
#' |---|---|---|
#' | `"ring_count"` | number of rings | size, or 0 for every size |
#' | `"ring_atoms"` | atoms on rings | size |
#' | `"hexagon_pairs"` | pairs of hexagons that face each other | |
#' | `"prism_stacks"` | pairs of rings that stack into a prism | size, or 0 |
#' | `"cage_atoms"` | atoms with a cage label | `"water"`, `"hexagonal"`, `"cubic"` or `"both"` |
#' | `"equator_count"` | hexagons around the waist of a cubic cage | |
#' | `"gyration_rg2"` | squared radius of gyration | ring size that weights the atoms |
#' | `"gyration_volume"` | volume of the ellipsoid with that tensor | as above |
#' | `"gyration_e2"` | pairwise products of its eigenvalues | as above |
#' | `"state"` | a state of `cv_add_state()` | its number |
#'
#' A state is a product of smooth steps, `cv_above()` and `cv_below()`. It
#' answers a question such as "does the frame have more than twenty hexagons in
#' a compact cluster" with a number from zero to one.
#'
#' @param bond Weight of a bond, from [rational_switch()].
#' @param max_ring Largest ring, from 3 to 10.
#' @param cv Result of `collective_variables()`.
#' @param frame A `dseams_frame`.
#' @param type Type to select. 0 is every atom.
#' @param atoms Atoms to select, counted from 1. `NULL` is every atom of `type`.
#' @param skin Margin of the lists in angstrom.
#' @param variable Name of a variable.
#' @param arg What the variable needs to know, see the table.
#' @param gradient Whether to give the derivative by the positions as well.
#' @param threshold Value of the variable where the step is one half.
#' @param width Width of the step. It is zero for a step that reads a state.
#' @param ... Steps from `cv_above()` and `cv_below()`.
#' @return `collective_variables()` returns a workspace of class `dseams_cv`,
#'   which `cv_rebuild()` returns too, invisibly. `cv_value()` returns a number.
#'   `cv_states()` returns one number for each state. Their attribute
#'   `gradient` has one row for each atom, and for states one layer for each.
#'   `cv_topology()` returns the numbers of listed `bonds`, `rings` and
#'   `hexagon_pairs`. `cv_add_state()` returns the number of the new state.
#' @examples
#' hexagon <- function(pull) {
#'   angle <- 2 * pi * (0:5) / 6
#'   radius <- 2.75 + c(pull, 0, 0, 0, 0, 0)
#'   cbind(15 + radius * cos(angle), 15 + radius * sin(angle), 15)
#' }
#' frame <- dseams_frame(hexagon(0), cell = 30)
#' cv <- collective_variables()
#' sapply(c(0, 0.75, 1, 1.25, 1.5), function(pull) {
#'   set_positions(frame, hexagon(pull))
#'   if (cv_needs_rebuild(cv, frame)) cv_rebuild(cv, frame)
#'   cv_value(cv, frame, "ring_count", 6)
#' })
#' ringed <- cv_add_state(cv, cv_above("ring_count", 0.5, 0.1, arg = 6))
#' cv_states(cv, frame)[ringed]
#' @export
collective_variables <- function(bond = rational_switch(), max_ring = 6L) {
  stopifnot(inherits(bond, "dseams_switch"))
  cv <- new.env(parent = emptyenv())
  cv$ptr <- .Call(.capi[["seams_r_cv_new"]], attr(bond, "par"), as.integer(max_ring))
  cv$states <- 0L
  structure(cv, class = "dseams_cv")
}

#' @rdname collective_variables
#' @export
cv_rebuild <- function(cv, frame, type = 0L, atoms = NULL, skin = 0.5) {
  .Call(.capi[["seams_r_cv_rebuild"]], .cv(cv), .sys(frame), as.integer(type),
        .atoms(atoms), as.double(skin))
  invisible(cv)
}

#' @rdname collective_variables
#' @export
cv_needs_rebuild <- function(cv, frame) {
  .Call(.capi[["seams_r_cv_needs_rebuild"]], .cv(cv), .sys(frame))
}

#' @rdname collective_variables
#' @export
cv_topology <- function(cv) {
  stats::setNames(.Call(.capi[["seams_r_cv_topology"]], .cv(cv)),
                  c("bonds", "rings", "hexagon_pairs"))
}

#' @rdname collective_variables
#' @export
cv_value <- function(cv, frame, variable, arg = NULL, gradient = FALSE) {
  what <- .variable(variable, arg)
  out <- .Call(.capi[["seams_r_cv_value"]], .cv(cv), .sys(frame), what$kind,
               what$arg, gradient)
  if (gradient) {
    structure(out[[1]], gradient = .columns(out[[2]], c("x", "y", "z")))
  } else {
    out[[1]]
  }
}

#' @rdname collective_variables
#' @export
cv_above <- function(variable, threshold = 0, width = 0, arg = NULL) {
  c(.variable(variable, arg), threshold = threshold, width = width, above = TRUE)
}

#' @rdname collective_variables
#' @export
cv_below <- function(variable, threshold = 0, width = 0, arg = NULL) {
  c(.variable(variable, arg), threshold = threshold, width = width, above = FALSE)
}

#' @rdname collective_variables
#' @export
cv_add_state <- function(cv, ...) {
  steps <- list(...)
  if (!length(steps)) {
    stop("a state needs at least one step", call. = FALSE)
  }
  ptr <- .cv(cv)
  place <- cv$states
  for (step in steps) {
    .Call(.capi[["seams_r_cv_clause"]], ptr, place, step$kind, step$arg,
          as.double(step$threshold), as.double(step$width), step$above)
    # The first step opens the state, also when a later one is refused.
    cv$states <- place + 1L
  }
  place + 1L
}

#' @rdname collective_variables
#' @export
cv_states <- function(cv, frame, gradient = FALSE) {
  out <- .Call(.capi[["seams_r_cv_states"]], .cv(cv), .sys(frame), gradient)
  if (gradient) structure(out[[1]], gradient = out[[2]]) else out[[1]]
}

.cv <- function(cv) {
  if (!inherits(cv, "dseams_cv")) {
    stop("expected the result of collective_variables()", call. = FALSE)
  }
  cv$ptr
}

# The place of a name is its code in seams.h plus one.
.variables <- c(
  "ring_count", "ring_atoms", "hexagon_pairs", "gyration_rg2",
  "gyration_volume", "state", "gyration_e2", "prism_stacks", "cage_atoms",
  "equator_count"
)

.variable <- function(variable, arg) {
  variable <- match.arg(variable, .variables)
  if (is.character(arg)) {
    labels <- c("water", "hexagonal", "cubic", "both")
    arg <- match(match.arg(arg, labels), labels) - 1L
  } else if (variable == "state") {
    if (is.null(arg)) {
      stop("a state is named by its number", call. = FALSE)
    }
    arg <- arg - 1L
  } else if (is.null(arg)) {
    # Without a ring size a gyration weights every atom alike.
    arg <- if (startsWith(variable, "gyration")) -1L else 0L
  }
  list(kind = match(variable, .variables) - 1L, arg = as.integer(arg))
}
