# Copyright (c) d-SEAMS developers
# .Call wrappers over include/seams.h. The libseams_lang frame API stays
# in dseams.R.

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
  ext <- .Call(seams_r_system)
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
  .Call(
    seams_r_read, sys, normalizePath(path, mustWork = TRUE),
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
  .Call(seams_r_count, sys)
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
  .Call(seams_r_threads, as.integer(n))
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
  out <- .Call(
    seams_r_chill, sys, cutoff, as.integer(type),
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
  out <- .Call(
    seams_r_steinhardt, sys, cutoff, as.integer(order),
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
  out <- .Call(
    seams_r_cages, sys, cutoff, as.integer(graph),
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
  out <- .Call(
    seams_r_signature, sys, cutoff, as.integer(graph), spec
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
    .Call(
      seams_r_knn, sys, as.integer(k), cutoff, as.integer(mutual)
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
  out <- .Call(seams_r_rdf, sys, rmax, as.integer(bins))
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
    .Call(seams_r_running_cn, sys, rmax, as.integer(bins)),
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
  .Call(seams_r_coordination, sys, rmax, as.integer(bins))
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
  .Call(seams_r_hbonds, sys, cutoff, as.integer(oxygen_type),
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
  out <- .Call(seams_r_directed_hbonds, sys,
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
  ext <- .Call(seams_r_hbond_tcf_new, .hbond_integer(max_lag, "max_lag"),
               .hbond_integer(origin_stride, "origin_stride"), dt, directed)
  class(ext) <- "dseams_hbond_lifetime"
  ext
}

#' @rdname seams_hbond_lifetime_new
#' @export
seams_hbond_lifetime_push <- function(lifetime, edges) {
  stopifnot(is.data.frame(edges), all(c("donor", "acceptor") %in% names(edges)))
  .Call(seams_r_hbond_tcf_push, lifetime, .hbond_integer(edges$donor, "donor"),
        .hbond_integer(edges$acceptor, "acceptor"))
  invisible(lifetime)
}

#' @rdname seams_hbond_lifetime_new
#' @export
seams_hbond_lifetime_curve <- function(lifetime) {
  out <- .Call(seams_r_hbond_tcf_curve, lifetime)
  names(out) <- c("lag_time", "intermittent", "continuous", "n_origins")
  as.data.frame(out)
}

#' @rdname seams_hbond_lifetime_new
#' @export
seams_hbond_lifetime_fit <- function(lifetime, t_start = 0, t_end = 0) {
  stopifnot(length(t_start) == 1L, length(t_end) == 1L)
  out <- .Call(seams_r_hbond_tcf_fit, lifetime, as.numeric(t_start), as.numeric(t_end))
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
seams_voronoi <- function(sys, seed_radius = 0) {
  stopifnot(inherits(sys, "dseams_system"), length(seed_radius) == 1L)
  cells <- .Call(seams_r_voronoi, sys, seed_radius)
  names(cells) <- c("volumes", "surface_areas", "site_offsets", "face_areas",
                    "neighbours", "shifts", "face_offsets", "vertex_offsets")
  cells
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
    .Call(
      seams_r_density, sys, as.integer(type), as.integer(bins),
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
  out <- .Call(seams_r_fingerprint, sys, cutoff, as.integer(hops))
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
  out <- .Call(seams_r_pairs, sys, spec)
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
  out <- .Call(seams_r_domains, sys, cutoff, spec, as.integer(subset))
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
  .tag(.Call(seams_r_prisms, sys, cutoff), "dseams_prisms")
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
    .Call(
      seams_r_monolayer, sys, cutoff, as.integer(max_depth),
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
    .Call(
      seams_r_vertices, sys, cutoff, as.integer(max_depth),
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
  .tag(.Call(seams_r_site, sys, spec), "dseams_sites")
}
