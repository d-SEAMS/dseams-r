# Copyright (c) d-SEAMS developers
# .Call wrappers over include/seams.h. The libseams_lang frame API stays
# in dseams.R.
#
# cpp11::cpp_register() records .Call(symbol) in src/cpp11.cpp.
# dseams_capi registers these routines. .capi holds their addresses so
# the generated table does not publish them from the main library.

.tag <- function(x, cls) {
  structure(x, class = c(cls, class(x)))
}

.chill_names <- c(
  "cubic", "hexagonal", "water", "interfacial", "clathrate",
  "interClathrate", "unclassified", "reCubic", "reHex"
)

#' Empty system handle
#'
#' [seams_system_read()] loads one frame into the handle. Later `seams_*`
#' calls analyse that frame. R frees the handle when the object is
#' collected.
#'
#' `print()` reports the atom count. `summary()` reports the same count.
#' Both return the handle, invisibly.
#'
#' @return A `dseams_system`. `print()` and `summary()` return the handle,
#'   invisibly.
#' @examples
#' sys <- seams_system_new()
#' sys
#' @export
seams_system_new <- function() {
  ext <- .Call(.capi[["seams_r_system"]])
  class(ext) <- "dseams_system"
  ext
}

#' Read one frame into a system.
#'
#' The path is a LAMMPS dump or an XYZ file on every build. When
#' [dseams_features()] reports `chemfiles`, it may be any format
#' chemfiles 0.10 reads (PDB, GRO, DCD, and the rest of that set). When
#' it reports `readcon`, a readcon `.con` file is read, and a `.convel`
#' file is read when the engine routes that extension.
#'
#' @param sys A `dseams_system`.
#' @param path Trajectory path. See the description for which formats
#'   this build reads.
#' @param frame 1-based frame index.
#' @param type Species filter. Negative keeps every atom. A positive
#'   value keeps that species number (a LAMMPS type, or an atomic number
#'   on a chemfiles or readcon frame).
#' @return The atom count. `sys` is updated in place. On failure the
#'   previous frame is kept and the call stops with the engine's message.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' @export
seams_system_read <- function(sys, path, frame = 1L, type = -1L) {
  .Call(.capi[["seams_r_read"]], sys, normalizePath(path, mustWork = TRUE),
    as.integer(frame), as.integer(type)
  )
}

#' Atom count stored on a system.
#'
#' @param sys A `dseams_system`.
#' @return An integer. Zero when the handle has no frame.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_system_count(sys)
#' @export
seams_system_count <- function(sys) {
  .Call(.capi[["seams_r_count"]], sys)
}

#' Set the OpenMP width used by the next analysis.
#'
#' @param n Thread count. Zero restores the library default.
#' @return The width the next analysis requests, as an integer. A
#'   negative `n` stops with the library's error text.
#' @examples
#' seams_set_num_threads(1L)
#' @export
seams_set_num_threads <- function(n) {
  .Call(.capi[["seams_r_threads"]], as.integer(n))
}

#' Original CHILL population counts
#'
#' Nine counts, in the same label order as [chill_plus()]: cubic,
#' hexagonal, water, interfacial, clathrate, interClathrate, unclassified,
#' reCubic, reHex. `graph = 0` is the cutoff neighbour list and
#' `graph = 1` is the mutual four-neighbour list. `rule = 0` is the
#' published CHILL+ rule and `rule = 1` is the OVITO variant.
#'
#' `print()` and `summary()` show the nine counts and return `x`,
#' invisibly.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param type Species filter. Zero keeps every atom.
#' @param graph `0` cutoff, `1` mutual.
#' @param rule `0` published, `1` OVITO.
#' @return An integer vector of length 9, class `dseams_chill`.
#'   Position `i` is the population of label `i - 1`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_chill(sys)
#' @export
seams_chill <- function(sys, cutoff = 3.5, type = 0L, graph = 0L, rule = 0L) {
  out <- .Call(.capi[["seams_r_chill"]], sys, cutoff, as.integer(type),
    as.integer(graph), as.integer(rule)
  )
  names(out) <- .chill_names
  .tag(out, "dseams_chill")
}

#' Local Steinhardt parameter on the cutoff shell.
#'
#' @param sys A `dseams_system`.
#' @param order Spherical-harmonic degree. 3, 4, 6, 8, or 12.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param average When true, the second element is the Lechner-Dellago average.
#' @return A list of class `dseams_order` with elements `ql` and `qlbar`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_steinhardt(sys, order = 6L)
#' @export
seams_steinhardt <- function(sys, order, cutoff = 3.5, average = FALSE) {
  out <- .Call(.capi[["seams_r_steinhardt"]], sys, cutoff, as.integer(order),
    as.integer(average)
  )
  names(out) <- c("ql", "qlbar")
  .tag(out, "dseams_order")
}

#' Disjoint cage population counts.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param graph `2` seeded, `1` mutual, `0` cutoff. These are the same
#'   graphs as `"seeded"`, `"mutual"`, and `"cutoff"` in [cages()].
#' @param k Neighbour count for the seeded graph.
#' @param complete When true, run ring-adjacent completion.
#' @return An integer vector `c(n_hex, n_cubic, n_water, n_both)`, class
#'   `dseams_cage_counts`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_cages(sys)
#' @export
seams_cages <- function(sys, cutoff = 3.5, graph = 2L, k = 4L,
                        complete = FALSE) {
  out <- .Call(.capi[["seams_r_cages"]], sys, cutoff, as.integer(graph),
    as.integer(k), as.integer(complete)
  )
  names(out) <- c("n_hex", "n_cubic", "n_water", "n_both")
  .tag(out, "dseams_cage_counts")
}

#' Closed cages of one ring census.
#'
#' @param sys A `dseams_system`.
#' @param spec Census text such as `"512"`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param graph `0` cutoff or `1` mutual.
#' @return An integer vector `c(n_cages, n_atoms)`, class `dseams_signature`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_signature_cages(sys, "512")
#' @export
seams_signature_cages <- function(sys, spec, cutoff = 3.5, graph = 0L) {
  out <- .Call(.capi[["seams_r_signature"]], sys, cutoff, as.integer(graph), spec
  )
  names(out) <- c("n_cages", "n_atoms")
  .tag(out, "dseams_signature")
}

#' Column count of a k-nearest neighbour list.
#'
#' @param sys A `dseams_system`.
#' @param k Neighbour count.
#' @param cutoff Nominal cutoff in angstrom.
#' @param mutual When true, keep the mutual graph.
#' @return An integer, class `dseams_nnz`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_neighbours_knn(sys)
#' @export
seams_neighbours_knn <- function(sys, k = 4L, cutoff = 3.5, mutual = TRUE) {
  .tag(
    .Call(.capi[["seams_r_knn"]], sys, as.integer(k), cutoff, as.integer(mutual)
    ),
    "dseams_nnz"
  )
}

#' Partial radial distribution.
#'
#' @param sys A `dseams_system`.
#' @param rmax Maximum radius in angstrom.
#' @param bins Bin count.
#' @return A list of class `dseams_rdf` with `r`, `g`, and `volume`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_rdf(sys)
#' @export
seams_rdf <- function(sys, rmax = 6, bins = 8L) {
  out <- .Call(.capi[["seams_r_rdf"]], sys, rmax, as.integer(bins))
  names(out) <- c("r", "g", "volume")
  .tag(out, "dseams_rdf")
}

#' Running coordination number.
#'
#' @param sys A `dseams_system`.
#' @param rmax Maximum radius in angstrom.
#' @param bins Bin count.
#' @return A numeric vector, class `dseams_running_cn`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_running_cn(sys)
#' @export
seams_running_cn <- function(sys, rmax = 6, bins = 8L) {
  .tag(
    .Call(.capi[["seams_r_running_cn"]], sys, rmax, as.integer(bins)),
    "dseams_running_cn"
  )
}

#' Coordination number integrated to `rmax`.
#'
#' @param sys A `dseams_system`.
#' @param rmax Cutoff in angstrom.
#' @param bins Bin count used by the integral.
#' @return A numeric scalar.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_coordination(sys)
#' @export
seams_coordination <- function(sys, rmax = 3.5, bins = 8L) {
  .Call(.capi[["seams_r_coordination"]], sys, rmax, as.integer(bins))
}

#' Hydrogen-bond count.
#'
#' Counts bonds between `oxygen_type` and `hydrogen_type`. In
#' `exampleTraj.lammpstrj` oxygen is type 2 and hydrogen is type 1.
#' The ice Ih cell has no hydrogen.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Heavy-atom cutoff in angstrom.
#' @param oxygen_type,hydrogen_type Species numbers.
#' @param dist Acceptor-H distance in angstrom.
#' @param angle O-O-H angle in degrees.
#' @return An integer.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("exampleTraj.lammpstrj"), type = -1L)
#' seams_hbonds(sys, oxygen_type = 2L, hydrogen_type = 1L)
#' @export
seams_hbonds <- function(sys, cutoff = 3.5, oxygen_type = 1L,
                         hydrogen_type = 2L, dist = 2.42, angle = 30) {
  .Call(.capi[["seams_r_hbonds"]], sys, cutoff, as.integer(oxygen_type),
        as.integer(hydrogen_type), dist, angle)
}

.hbond_integer <- function(x, name) {
  if (!is.numeric(x) || anyNA(x) || any(!is.finite(x)) ||
      any(x != trunc(x)) || any(abs(x) > .Machine$integer.max)) {
    stop(name, " must contain finite integers in the R integer range",
         call. = FALSE)
  }
  as.integer(x)
}

#' Directed hydrogen-bond geometry
#'
#' Select heavy-atom donor and acceptor species independently. Hydrogen
#' atoms are assigned to the nearest heavy atom in their molecule. Each
#' row represents a donor-hydrogen-acceptor triplet, with the stored atom
#' IDs rather than row indices. Use persistent IDs across trajectory
#' frames to measure the lifetime of the same donor-acceptor pair.
#'
#' @param sys A `dseams_system` containing all atom species and molecule IDs.
#' @param donor_types,acceptor_types Integer heavy-atom species vectors.
#' @param hydrogen_type Integer hydrogen species.
#' @param cutoff Donor-acceptor cutoff in angstrom.
#' @param dist Acceptor-hydrogen cutoff in angstrom.
#' @param angle Acceptor-first angular cutoff in degrees; zero is linear.
#' @param exclude_same_mol Exclude bonds within one molecule.
#' @return A data frame with atom IDs `donor`, `hydrogen`, `acceptor`,
#'   distances `d_DA` and `d_AH` in angstrom, and `angle` in degrees.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("exampleTraj.lammpstrj"), type = -1L)
#' head(seams_directed_hbonds(sys, 2L, 2L, hydrogen_type = 1L))
#' @export
seams_directed_hbonds <- function(sys, donor_types, acceptor_types,
                                  hydrogen_type = 2L, cutoff = 3.5,
                                  dist = 2.42, angle = 30,
                                  exclude_same_mol = TRUE) {
  stopifnot(inherits(sys, "dseams_system"),
            length(hydrogen_type) == 1L, length(exclude_same_mol) == 1L,
            is.logical(exclude_same_mol), !is.na(exclude_same_mol))
  out <- .Call(.capi[["seams_r_directed_hbonds"]], sys,
               .hbond_integer(donor_types, "donor_types"),
               .hbond_integer(acceptor_types, "acceptor_types"),
               .hbond_integer(hydrogen_type, "hydrogen_type"),
               cutoff, dist, angle, exclude_same_mol)
  names(out) <- c("donor", "hydrogen", "acceptor", "d_DA", "d_AH", "angle")
  as.data.frame(out)
}

#' Streaming hydrogen-bond lifetime curves
#'
#' Create an accumulator, push the donor and acceptor IDs from each
#' equally spaced saved frame, and read its intermittent correlation
#' and continuous survival curves. Duplicate donor-acceptor pairs in one
#' frame count once. Push an empty data frame when a frame has no bonds.
#'
#' The intermittent curve counts a pair present at the origin and lag,
#' even if it broke in between. Continuous survival requires its presence
#' at every retained frame; events between saved frames are unresolved.
#' The native accumulator is freed when its R handle is collected.
#'
#' @param max_lag Nonnegative maximum lag in saved frames.
#' @param dt Positive time interval between saved frames.
#' @param origin_stride Positive stride between time origins, in frames.
#' @param directed Treat donor and acceptor as an ordered pair.
#' @param lifetime A lifetime accumulator from `seams_hbond_lifetime_new()`.
#' @param edges Data frame with integer `donor` and `acceptor` atom ID
#'   columns, such as the output of [seams_directed_hbonds()].
#' @param t_start,t_end Optional fit window bounds in the same units as `dt`;
#'   zero uses the full curve.
#' @return `seams_hbond_lifetime_new()` returns an accumulator handle.
#'   `seams_hbond_lifetime_push()` updates it and returns invisibly.
#'   `seams_hbond_lifetime_curve()` returns a data frame with `lag_time`
#'   in units of `dt`, `intermittent`, `continuous`, and `n_origins`
#'   (number of eligible origin frames per lag).
#'   `seams_hbond_lifetime_fit()` returns a named numeric vector with
#'   `tau_c_int`, `tau_c_exp`, `tau_s_int`, and `tau_s_exp`.
#' @examples
#' lifetime <- seams_hbond_lifetime_new(max_lag = 2L, dt = 0.5)
#' pair <- data.frame(donor = 11L, acceptor = 21L)
#' seams_hbond_lifetime_push(lifetime, pair)
#' seams_hbond_lifetime_push(lifetime, pair[FALSE, ])
#' seams_hbond_lifetime_push(lifetime, pair)
#' seams_hbond_lifetime_curve(lifetime)
#' seams_hbond_lifetime_fit(lifetime)
#' @export
seams_hbond_lifetime_new <- function(max_lag, dt, origin_stride = 1L,
                                     directed = TRUE) {
  stopifnot(length(max_lag) == 1L, length(dt) == 1L,
            length(origin_stride) == 1L, length(directed) == 1L,
            is.logical(directed), !is.na(directed))
  ext <- .Call(.capi[["seams_r_hbond_tcf_new"]], .hbond_integer(max_lag, "max_lag"),
               .hbond_integer(origin_stride, "origin_stride"), dt, directed)
  class(ext) <- "dseams_hbond_lifetime"
  ext
}

#' @rdname seams_hbond_lifetime_new
#' @export
seams_hbond_lifetime_push <- function(lifetime, edges) {
  stopifnot(is.data.frame(edges), all(c("donor", "acceptor") %in% names(edges)))
  .Call(.capi[["seams_r_hbond_tcf_push"]], lifetime, .hbond_integer(edges$donor, "donor"),
        .hbond_integer(edges$acceptor, "acceptor"))
  invisible(lifetime)
}

#' @rdname seams_hbond_lifetime_new
#' @export
seams_hbond_lifetime_curve <- function(lifetime) {
  out <- .Call(.capi[["seams_r_hbond_tcf_curve"]], lifetime)
  names(out) <- c("lag_time", "intermittent", "continuous", "n_origins")
  as.data.frame(out)
}

#' @rdname seams_hbond_lifetime_new
#' @export
seams_hbond_lifetime_fit <- function(lifetime, t_start = 0, t_end = 0) {
  stopifnot(length(t_start) == 1L, length(t_end) == 1L)
  out <- .Call(.capi[["seams_r_hbond_tcf_fit"]], lifetime, as.numeric(t_start), as.numeric(t_end))
  names(out) <- c("tau_c_int", "tau_c_exp", "tau_s_int", "tau_s_exp")
  out
}

#' Ordinary periodic Voronoi cell geometry
#'
#' Tessellate all sites stored on a periodic system. The certified
#' native construction includes periodic images of each generator.
#' Geometry is copied into R arrays so it outlives the system.
#'
#' @param sys A `dseams_system` containing the selected sites and cell.
#' @param seed_radius Initial neighbour search radius in angstrom; zero
#'   estimates it from the site density. The search expands as needed.
#' @param radii `NULL`, or one radius for each site in angstrom. The cells
#'   are then radical: a point belongs to the site for which the squared
#'   distance less the squared radius is least.
#' @return A list of `volumes` (cubic angstrom) and `surface_areas`
#'   (square angstrom), zero-based `site_offsets` delimiting face rows,
#'   `face_areas`, one-based frame indices `neighbours`, an integer
#'   `shifts` matrix (lattice image triples), zero-based `face_offsets`
#'   delimiting vertex rows, and a three-column `vertex_offsets` matrix
#'   of outward-wound Cartesian displacements from the cell's site.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' cells <- seams_voronoi(sys)
#' length(cells$volumes)
#' sum(cells$volumes)
#' @export
seams_voronoi <- function(sys, seed_radius = 0, radii = NULL) {
  stopifnot(inherits(sys, "dseams_system"), length(seed_radius) == 1L)
  cells <- .Call(.capi[["seams_r_voronoi"]], sys, seed_radius,
                 if (!is.null(radii)) as.double(radii))
  names(cells) <- c("volumes", "surface_areas", "site_offsets", "face_areas",
                    "neighbours", "shifts", "face_offsets", "vertex_offsets")
  cells
}

#' SOAP power spectrum of every atom
#'
#' With the built-in backend one atom has
#' `n_max * (n_max + 1) / 2 * (l_max + 1)` entries. They run over the pairs
#' `(k, k')` of radial functions with `k <= k'`, and over the degree fastest.
#'
#' @param sys A `dseams_system` with a periodic cell.
#' @param n_max Number of radial functions, at least 1.
#' @param l_max Largest degree of the spherical harmonics.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param sigma Width of the Gaussians in angstrom.
#' @param route `"component"` is the faster route. `"angle"` sums over
#'   the spherical harmonics of the library. The two agree to rounding. `"process"` takes the
#'   route that the environment variable `SEAMS_SOAP` names, or
#'   `"component"`. An engine built with rgdesc has a route of its own and
#'   refuses the other two.
#' @return A numeric matrix with one column for each atom.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' dim(seams_soap(sys, n_max = 2L, l_max = 2L))
#' @export
seams_soap <- function(sys, n_max = 4L, l_max = 4L, cutoff = 3.5, sigma = 0.5,
                       route = c("process", "component", "angle")) {
  stopifnot(inherits(sys, "dseams_system"))
  route <- match.arg(route)
  .Call(.capi[["seams_r_soap"]], sys, as.integer(n_max), as.integer(l_max),
    as.numeric(cutoff), as.numeric(sigma),
    match(route, c("process", "component", "angle")) - 1L
  )
}

#' Number density along one cell axis.
#'
#' @param sys A `dseams_system`.
#' @param type Species filter.
#' @param bins Bin count.
#' @param axis 0, 1, or 2.
#' @return A numeric vector, class `dseams_density`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_density_axis(sys)
#' @export
seams_density_axis <- function(sys, type = 0L, bins = 4L, axis = 2L) {
  .tag(
    .Call(.capi[["seams_r_density"]], sys, as.integer(type), as.integer(bins),
      as.integer(axis)
    ),
    "dseams_density"
  )
}

#' Topological fingerprint summary.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param hops Neighbourhood depth.
#' @return An integer vector `c(key_length, ring_sum)`, class
#'   `dseams_fingerprint`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_fingerprint(sys)
#' @export
seams_fingerprint <- function(sys, cutoff = 3.5, hops = 2L) {
  out <- .Call(.capi[["seams_r_fingerprint"]], sys, cutoff, as.integer(hops))
  names(out) <- c("key_length", "ring_sum")
  .tag(out, "dseams_fingerprint")
}

#' Mutual nearest unlike contacts.
#'
#' `spec` names each LAMMPS type. The ice Ih cell is one species, so the
#' pair count is zero.
#'
#' @param sys A `dseams_system`.
#' @param spec Site-table text such as `"1=cationHead"`.
#' @return An integer vector `c(n_pairs, n_cation, n_anion)`, class
#'   `dseams_contacts`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_contact_pairs(sys, "1=cationHead")
#' @export
seams_contact_pairs <- function(sys, spec) {
  out <- .Call(.capi[["seams_r_pairs"]], sys, spec)
  names(out) <- c("n_pairs", "n_cation", "n_anion")
  .tag(out, "dseams_contacts")
}

#' Largest polar or apolar domain.
#'
#' `subset = 0` is apolar and `subset = 1` is polar. On the ice Ih cell
#' the three numbers are zero.
#'
#' @param sys A `dseams_system`.
#' @param spec Site-table text.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param subset `0` apolar, `1` polar.
#' @return A numeric vector `c(n_subset, largest, percolation)`, class
#'   `dseams_domains`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_domains(sys, "1=waterO")
#' @export
seams_domains <- function(sys, spec, cutoff = 3.5, subset = 0L) {
  out <- .Call(.capi[["seams_r_domains"]], sys, cutoff, spec, as.integer(subset))
  names(out) <- c("n_subset", "largest", "percolation")
  .tag(out, "dseams_domains")
}

#' Perfect prism counts by ring size.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @return An integer vector of length 7, class `dseams_prisms`. Index 7
#'   is size 6.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_prisms(sys)
#' @export
seams_prisms <- function(sys, cutoff = 3.5) {
  .tag(.Call(.capi[["seams_r_prisms"]], sys, cutoff), "dseams_prisms")
}

#' Primitive-ring histogram of a monolayer.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param max_depth Largest ring size.
#' @param sheet_area Sheet area in square angstrom.
#' @return An integer vector, class `dseams_monolayer`. `counts[k + 1]` is
#'   size `k`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_monolayer(sys)
#' @export
seams_monolayer <- function(sys, cutoff = 3.5, max_depth = 6L,
                            sheet_area = 100) {
  .tag(
    .Call(.capi[["seams_r_monolayer"]], sys, cutoff, as.integer(max_depth),
      sheet_area
    ),
    "dseams_monolayer"
  )
}

#' Atom indices of one primitive ring.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param max_depth Largest ring size.
#' @param index Ring index, from 0.
#' @return An integer vector, class `dseams_vertices`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_rings_vertices(sys)
#' @export
seams_rings_vertices <- function(sys, cutoff = 3.5, max_depth = 6L,
                                 index = 0L) {
  .tag(
    .Call(.capi[["seams_r_vertices"]], sys, cutoff, as.integer(max_depth),
      as.integer(index)
    ),
    "dseams_vertices"
  )
}

#' Per-atom site kind.
#'
#' @param sys A `dseams_system`.
#' @param spec Site-table text such as `"1=waterO"`.
#' @return An integer vector, class `dseams_sites`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_site_table(sys, "1=waterO")
#' @export
seams_site_table <- function(sys, spec) {
  .tag(.Call(.capi[["seams_r_site"]], sys, spec), "dseams_sites")
}

#' C API ABI and version metadata.
#'
#' @return A list with `abi`, `version`, `major`, `minor`, `patch`, and
#'   `version_string`.
#' @examples
#' seams_capi_info()
#' @export
seams_capi_info <- function() {
  out <- .Call(.capi[["seams_r_capi_info"]])
  names(out) <- c(
    "abi", "version", "major", "minor", "patch", "version_string"
  )
  out
}

#' Human-readable CHILL/CHILL+ label name.
#'
#' @param label Integer label code (0 to 8).
#' @return A character string.
#' @examples
#' seams_label_name(1L)
#' @export
seams_label_name <- function(label) {
  .Call(.capi[["seams_r_label_name"]], as.integer(label))
}

#' Human-readable ring symmetry name.
#'
#' @param symmetry Integer ring symmetry code (0 to 11).
#' @return A character string.
#' @examples
#' seams_ring_symmetry_name(2L)
#' @export
seams_ring_symmetry_name <- function(symmetry) {
  .Call(.capi[["seams_r_ring_symmetry_name"]], as.integer(symmetry))
}

#' Populate a system handle from R arrays.
#'
#' @param sys A `dseams_system`.
#' @param xyz Numeric matrix with `n` rows and 3 columns (`x`, `y`, `z`)
#'   in angstrom.
#' @param box Numeric vector of length 9:
#'   `c(ox, oy, oz, lx, ly, lz, xy, xz, yz)`.
#' @param types Optional integer vector of atom types of length `n`.
#' @param ids Optional integer vector of atom IDs of length `n`.
#' @return The atom count `n`, invisibly.
#' @examples
#' sys <- seams_system_new()
#' xyz <- matrix(c(1, 2, 3, 1.5, 2, 3, 1, 2.8, 3), ncol = 3, byrow = TRUE)
#' box <- c(0, 0, 0, 20, 20, 20, 0, 0, 0)
#' seams_system_set_atoms(sys, xyz, box)
#' seams_system_count(sys)
#' @export
seams_system_set_atoms <- function(sys, xyz, box, types = NULL, ids = NULL) {
  xyz <- as.matrix(xyz)
  storage.mode(xyz) <- "double"
  box <- as.numeric(box)
  types_arg <- if (is.null(types)) NULL else as.integer(types)
  ids_arg <- if (is.null(ids)) NULL else as.integer(ids)
  invisible(.Call(.capi[["seams_r_set_atoms"]], sys, xyz, box, types_arg, ids_arg
  ))
}

#' Simulation box stored on a system.
#'
#' @param sys A `dseams_system`.
#' @return Named numeric vector of length 9 (`ox`, `oy`, `oz`, `lx`, `ly`,
#'   `lz`, `xy`, `xz`, `yz`).
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_system_box(sys)
#' @export
seams_system_box <- function(sys) {
  out <- .Call(.capi[["seams_r_box"]], sys)
  names(out) <- c("ox", "oy", "oz", "lx", "ly", "lz", "xy", "xz", "yz")
  out
}

#' Atom positions stored on a system.
#'
#' @param sys A `dseams_system`.
#' @return Numeric matrix with `n` rows and columns `x`, `y`, `z`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' head(seams_system_positions(sys))
#' @export
seams_system_positions <- function(sys) {
  out <- .Call(.capi[["seams_r_positions"]], sys)
  colnames(out) <- c("x", "y", "z")
  out
}

#' Atom types stored on a system.
#'
#' @param sys A `dseams_system`.
#' @return An integer vector of atom types.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' head(seams_system_types(sys))
#' @export
seams_system_types <- function(sys) {
  .Call(.capi[["seams_r_types"]], sys)
}

#' Atom IDs stored on a system.
#'
#' @param sys A `dseams_system`.
#' @return An integer vector of atom IDs.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' head(seams_system_ids(sys))
#' @export
seams_system_ids <- function(sys) {
  .Call(.capi[["seams_r_ids"]], sys)
}

#' Molecules of the atoms stored on a system.
#'
#' @param sys A `dseams_system`.
#' @param molecules Integer vector with one molecule number for each atom.
#' @return `seams_system_molecules()` returns an integer vector.
#'   `seams_system_set_molecules()` returns the system, invisibly.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_system_set_molecules(sys, seq_len(128L))
#' head(seams_system_molecules(sys))
#' @export
seams_system_molecules <- function(sys) {
  .Call(.capi[["seams_r_mols"]], sys)
}

#' @rdname seams_system_molecules
#' @export
seams_system_set_molecules <- function(sys, molecules) {
  invisible(.Call(.capi[["seams_r_set_mols"]], sys, as.integer(molecules)))
}

#' Move the atoms stored on a system.
#'
#' Types and ids stay. A failed call leaves the system as it was.
#'
#' @param sys A `dseams_system`.
#' @param xyz Numeric matrix with one row for each atom, in angstrom.
#' @param box `NULL` to keep the cell, or its nine numbers as for
#'   [seams_system_set_atoms()].
#' @param enable `TRUE` keeps a second copy of the atoms, about 72 bytes for
#'   each, so that `seams_system_set_positions()` reads its input once.
#' @return The system, invisibly.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_system_set_positions(sys, seams_system_positions(sys) + 0.1)
#' @export
seams_system_set_positions <- function(sys, xyz, box = NULL) {
  xyz <- unname(as.matrix(xyz))
  storage.mode(xyz) <- "double"
  invisible(.Call(.capi[["seams_r_set_positions"]], sys, xyz,
                  if (!is.null(box)) as.double(box)))
}

#' @rdname seams_system_set_positions
#' @export
seams_system_stage_positions <- function(sys, enable = TRUE) {
  invisible(.Call(.capi[["seams_r_stage_positions"]], sys, isTRUE(enable)))
}

#' Shell symmetry labels on a system.
#'
#' @param sys A `dseams_system`.
#' @param shell_rmsd Scale-free residual ceiling when positive. A
#'   non-positive value selects the library ceiling.
#' @return An integer vector: `0` ice Ih, `1` ice Ic, `2` stacking-disordered,
#'   `-1` otherwise.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' table(seams_system_symmetry(sys))
#' @export
seams_system_symmetry <- function(sys, shell_rmsd = 0.12) {
  .Call(.capi[["seams_r_system_symmetry"]], sys, shell_rmsd)
}

#' Local q4 and q6 on the cutoff shell of a system.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param type Species filter.
#' @return A data.frame with columns `q4` and `q6`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' head(seams_q4q6(sys))
#' @export
seams_q4q6 <- function(sys, cutoff = 3.5, type = 0L) {
  out <- .Call(.capi[["seams_r_q4q6"]], sys, cutoff, as.integer(type))
  data.frame(q4 = out[[1L]], q6 = out[[2L]])
}

#' Lechner-Dellago q6bar summary on a system.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param type Species filter.
#' @param ice_cut Threshold on `q6bar` for counting ice-like atoms.
#' @return A list with `q6bar`, `mean`, `median`, and `n_ice`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_q6bar(sys)[c("mean", "median", "n_ice")]
#' @export
seams_q6bar <- function(sys, cutoff = 3.5, type = 0L, ice_cut = 0.36) {
  out <- .Call(.capi[["seams_r_q6bar"]], sys, cutoff, as.integer(type), ice_cut
  )
  names(out) <- c("q6bar", "mean", "median", "n_ice")
  out
}

#' Steinhardt q_l and Lechner-Dellago average on the cutoff or mutual graph.
#'
#' @param sys A `dseams_system`.
#' @param order Spherical-harmonic degree (3, 4, 6, 8, or 12).
#' @param cutoff Neighbour cutoff in angstrom.
#' @param type Species filter.
#' @param graph `0` cutoff, `1` mutual.
#' @return A list of class `dseams_order` with elements `ql` and `qlbar`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_ql(sys, order = 6L, graph = 0L)
#' @export
seams_ql <- function(sys, order = 6L, cutoff = 3.5, type = 0L, graph = 0L) {
  out <- .Call(.capi[["seams_r_ql"]], sys, cutoff, as.integer(type),
    as.integer(order), as.integer(graph)
  )
  names(out) <- c("ql", "qlbar")
  .tag(out, "dseams_order")
}

#' Per-atom cage membership labels on a system.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param type Species filter.
#' @param graph `2` seeded, `1` mutual, `0` cutoff.
#' @param k Neighbour count for the seeded graph.
#' @param complete When true, run ring-adjacent completion.
#' @return An integer vector (`0` water, `1` hexagonal, `2` cubic, `3` both)
#'   with `counts` attribute `c(n_hex, n_cubic, n_water, n_both)`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' table(seams_cages_labels(sys))
#' @export
seams_cages_labels <- function(sys, cutoff = 3.5, type = 0L, graph = 2L,
                               k = 4L, complete = FALSE) {
  out <- .Call(.capi[["seams_r_cages_labels"]], sys, cutoff, as.integer(type),
    as.integer(graph), as.integer(k), as.integer(complete)
  )
  labels <- out[[1L]]
  counts <- out[[2L]]
  names(counts) <- c("n_hex", "n_cubic", "n_water", "n_both")
  attr(labels, "counts") <- counts
  labels
}

#' Closed cages of one ring census with a face-edge length window.
#'
#' @param sys A `dseams_system`.
#' @param spec Census text such as `"512"`.
#' @param edge Inclusive face-edge length window. An empty string keeps
#'   the default 2.65, 3.15. `none`, `off`, and `false` disable it.
#'   `LO,HI`, `LO:HI`, and `LO/HI` set inclusive bounds, with `lo` >= 0
#'   and `lo` < `hi`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param type Species filter.
#' @param graph `0` cutoff or `1` mutual.
#' @return An integer vector `c(n_cages, n_atoms)`, class `dseams_signature`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_signature_cages_edge(sys, "512")
#' @export
seams_signature_cages_edge <- function(sys, spec, edge = "", cutoff = 3.5,
                                       type = 0L, graph = 0L) {
  out <- .Call(.capi[["seams_r_signature_edge"]], sys, cutoff,
    as.integer(type), as.integer(graph), spec, edge
  )
  names(out) <- c("n_cages", "n_atoms")
  .tag(out, "dseams_signature")
}

#' CSR neighbour list on a system.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param type Species filter.
#' @param graph `0` cutoff or `1` mutual. The seeded graph is for cages
#'   only.
#' @return A list with `offsets`, `cols` (0-based indices), and `n_rows`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' nb <- seams_neighbours(sys)
#' length(nb$cols)
#' @export
seams_neighbours <- function(sys, cutoff = 3.5, type = 0L, graph = 0L) {
  out <- .Call(.capi[["seams_r_neighbours"]], sys, cutoff, as.integer(type), as.integer(graph)
  )
  names(out) <- c("offsets", "cols", "n_rows")
  out
}

#' Primitive ring census, labels, and ring fraction on a system.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param type Species filter.
#' @param graph `0` cutoff or `1` mutual.
#' @param max_depth Largest ring size.
#' @return A list with `n_rings`, `histogram` (sizes `0..max_depth`),
#'   `sizes`, `symmetry`, and `fraction`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_rings(sys)$n_rings
#' @export
seams_rings <- function(sys, cutoff = 3.5, type = 0L, graph = 0L,
                        max_depth = 6L) {
  out <- .Call(.capi[["seams_r_rings"]], sys, cutoff, as.integer(type),
    as.integer(graph), as.integer(max_depth)
  )
  names(out) <- c("n_rings", "histogram", "sizes", "symmetry", "fraction")
  out
}

#' Chordless rings of a given size on a system.
#'
#' @param sys A `dseams_system`.
#' @param size Ring size (3 to 12).
#' @param cutoff Neighbour cutoff in angstrom.
#' @param type Species filter.
#' @param graph `0` cutoff or `1` mutual.
#' @return A list with `n_rings`, `rings` (matrix of 0-based atom indices),
#'   and `per_atom` counts.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_rings_chordless(sys, size = 6L)$n_rings
#' @export
seams_rings_chordless <- function(sys, size = 6L, cutoff = 3.5, type = 0L,
                                  graph = 0L) {
  out <- .Call(.capi[["seams_r_rings_chordless"]], sys, cutoff,
    as.integer(type), as.integer(graph), as.integer(size)
  )
  names(out) <- c("n_rings", "rings", "per_atom")
  out
}

#' Frame and per-atom topological fingerprints on a system.
#'
#' @param sys A `dseams_system`.
#' @param cutoff Neighbour cutoff in angstrom.
#' @param hops Neighbourhood depth.
#' @param type Species filter.
#' @param k Neighbour count.
#' @param graph `0` cutoff or `1` mutual.
#' @param color_types Whether to include species colors in the fingerprint.
#' @return A list with `key`, `atom_keys`, and `rings`.
#' @examples
#' sys <- seams_system_new()
#' seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' fp <- seams_fingerprint_atoms(sys)
#' length(fp$atom_keys)
#' @export
seams_fingerprint_atoms <- function(sys, cutoff = 3.5, hops = 2L, type = 0L,
                                    k = 4L, graph = 0L,
                                    color_types = FALSE) {
  out <- .Call(.capi[["seams_r_fingerprint_atoms"]], sys, cutoff,
    as.integer(type), as.integer(k), as.integer(graph),
    as.integer(hops), as.integer(color_types)
  )
  names(out) <- c("key", "atom_keys", "rings")
  out
}

#' Planar ice/brine front analysis on a system.
#'
#' @param sys A `dseams_system`.
#' @param ice Integer vector of length equal to the atom count
#'   (`1` ice, `0` non-ice).
#' @param water_type Water species filter (`0` for all).
#' @param ion_type Ion species filter (`0` for none).
#' @param n_bins Number of profile bins along `axis`.
#' @param axis Axis index (`0`, `1`, or `2`).
#' @return A list with `fronts`, `rejection`, `profile`, and `pockets`.
#' @examples
#' sys <- seams_system_new()
#' n <- seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
#' seams_brine(sys, rep(1L, n), n_bins = 4L)
#' @export
seams_brine <- function(sys, ice, water_type = 0L, ion_type = 0L,
                        n_bins = 8L, axis = 2L) {
  out <- .Call(.capi[["seams_r_brine"]], sys, as.integer(ice),
    as.integer(water_type), as.integer(ion_type),
    as.integer(n_bins), as.integer(axis)
  )
  fronts <- out[[1L]]
  names(fronts) <- c("z_enter", "z_exit", "thickness", "found")
  rejection <- out[[2L]]
  names(rejection) <- c("c_ice", "c_liquid", "k", "defined")
  profile <- data.frame(
    z_mid = out[[3L]],
    molality = out[[4L]],
    ice_fraction = out[[5L]]
  )
  pockets <- out[[6L]]
  names(pockets) <- c("n_pockets", "reservoir_waters")
  list(
    fronts = fronts,
    rejection = rejection,
    profile = profile,
    pockets = pockets
  )
}
