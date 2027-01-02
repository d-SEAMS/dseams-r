# Copyright (c) d-SEAMS developers

#' @description
#' Structural analysis of water and ice in one molecular-dynamics frame.
#' Reads a LAMMPS dump, an XYZ file, a CON file, or a chemfiles trajectory
#' and returns data frames of CHILL+
#' ice labels, primitive ring counts, hexagonal and double-diamond cages,
#' and Steinhardt bond-orientational order parameters.
#'
#' @details
#' [dseams_example()] names the dumps shipped with the package.
#' [read_frame()] loads one frame, and [dseams_frame()] makes one from a
#' matrix. [dseams_features()] reports which readers this build compiled.
#' Every analysis takes such a frame: [chill_plus()], [primitive_rings()],
#' [cages()] and [symmetry()] name ice, [tetrahedral_order()],
#' [steinhardt()] and [voronoi_cells()] measure local order,
#' [mean_squared_displacement()] and [reorientation()] follow molecules over
#' many frames, [pore_profiles()] and [host_guest()] describe a pore, and
#' [collective_variables()] gives smooth counts with gradients. The `seams_*`
#' functions are the C API one call at a time on a system handle, with radial
#' distribution, coordination, prisms, domains, monolayers and fingerprints.
#'
#' Cite Goswami, Goswami and Singh (2020), Journal of Chemical Information
#' and Modeling. `citation("dseams")` prints the record.
#'
#' @references
#' Goswami, R., Goswami, A. and Singh, J. K. (2020).
#' d-SEAMS: Deferred Structural Elucidation Analysis for Molecular
#' Simulations.
#' *Journal of Chemical Information and Modeling* 60, 2169-2177.
#' \doi{10.1021/acs.jcim.0c00031}
#'
#' Nguyen, A. H. and Molinero, V. (2015). Identification of clathrate
#' hydrates, hexagonal ice, cubic ice, and liquid water in simulations:
#' the CHILL+ algorithm.
#' *The Journal of Physical Chemistry B* 119, 9369-9376.
#' \doi{10.1021/jp510289t}
#'
#' Franzblau, D. S. (1991). Computation of ring statistics for network
#' models of solids. *Physical Review B* 44, 4925.
#' \doi{10.1103/PhysRevB.44.4925}
#'
#' Steinhardt, P. J., Nelson, D. R. and Ronchetti, M. (1983).
#' Bond-orientational order in liquids and glasses.
#' *Physical Review B* 28, 784.
#' \doi{10.1103/PhysRevB.28.784}
#'
#' @examples
#' frame <- read_frame(dseams_example("ice1h.lammpstrj"), type = -1L)
#' table(chill_plus(frame)$name)
#'
#' @useDynLib dseams, .registration = TRUE
"_PACKAGE"

# The same names, in the same order, as src/seams_capi_table.h.
.capi_syms <- c(
  "seams_r_box",
  "seams_r_brine",
  "seams_r_cages",
  "seams_r_cages_labels",
  "seams_r_capi_info",
  "seams_r_chill",
  "seams_r_coordination",
  "seams_r_count",
  "seams_r_coverage",
  "seams_r_cv_clause",
  "seams_r_cv_needs_rebuild",
  "seams_r_cv_new",
  "seams_r_cv_rebuild",
  "seams_r_cv_states",
  "seams_r_cv_topology",
  "seams_r_cv_value",
  "seams_r_density",
  "seams_r_density_line",
  "seams_r_directed_hbonds",
  "seams_r_domains",
  "seams_r_fingerprint",
  "seams_r_fingerprint_atoms",
  "seams_r_hbond_edges",
  "seams_r_hbond_tcf_curve",
  "seams_r_hbond_tcf_fit",
  "seams_r_hbond_tcf_new",
  "seams_r_hbond_tcf_push",
  "seams_r_hbonds",
  "seams_r_host_guest",
  "seams_r_ids",
  "seams_r_knn",
  "seams_r_label_name",
  "seams_r_local_order",
  "seams_r_molecule_centres",
  "seams_r_molecule_dipoles",
  "seams_r_mols",
  "seams_r_monolayer",
  "seams_r_msd_curve",
  "seams_r_msd_fit",
  "seams_r_msd_new",
  "seams_r_msd_push",
  "seams_r_neighbours",
  "seams_r_orientation_order",
  "seams_r_pairs",
  "seams_r_pore_frame",
  "seams_r_pore_profiles",
  "seams_r_positions",
  "seams_r_prisms",
  "seams_r_q4q6",
  "seams_r_q6bar",
  "seams_r_ql",
  "seams_r_quenched",
  "seams_r_rdf",
  "seams_r_read",
  "seams_r_reorient_curve",
  "seams_r_reorient_fit",
  "seams_r_reorient_new",
  "seams_r_reorient_push",
  "seams_r_ring_symmetry_name",
  "seams_r_rings",
  "seams_r_rings_chordless",
  "seams_r_rings_winding",
  "seams_r_running_cn",
  "seams_r_set_atoms",
  "seams_r_set_mols",
  "seams_r_set_positions",
  "seams_r_signature",
  "seams_r_signature_edge",
  "seams_r_site",
  "seams_r_soap",
  "seams_r_stage_positions",
  "seams_r_steinhardt",
  "seams_r_switch",
  "seams_r_system",
  "seams_r_system_symmetry",
  "seams_r_threads",
  "seams_r_types",
  "seams_r_unwrap",
  "seams_r_unwrap_centres",
  "seams_r_vertices",
  "seams_r_voronoi",
  "seams_r_water_vectors"
)

# Windows installs the DLLs under libs/<arch>/. An empty arch is the Unix
# layout, libs/<name>. src/ is where pkgload::load_all leaves the objects
# before install. .onLoad and the unload test both call this.
dseams_capi_path <- function(pkg_dir, arch = .Platform$r_arch) {
  if (!is.character(pkg_dir) || length(pkg_dir) != 1L || !nzchar(pkg_dir)) {
    stop("package directory is missing", call. = FALSE)
  }
  if (!is.character(arch) || length(arch) != 1L || is.na(arch)) {
    stop("arch is missing", call. = FALSE)
  }
  capi_so <- paste0("dseams_capi", .Platform$dynlib.ext)
  candidates <- file.path(pkg_dir, "libs", capi_so)
  if (nzchar(arch)) {
    candidates <- c(file.path(pkg_dir, "libs", arch, capi_so), candidates)
  }
  candidates <- c(candidates, file.path(pkg_dir, "src", capi_so))
  found <- candidates[file.exists(candidates)]
  if (!length(found)) {
    stop("cannot find ", capi_so, call. = FALSE)
  }
  found[[1L]]
}

.onLoad <- function(libname, pkgname) {
  # useDynLib has already run R_init_dseams. The registrar is linked
  # against that library, so loading it does not cache a callable table.
  if (!"dseams_capi" %in% names(getLoadedDLLs())) {
    pkg_dir <- getNamespaceInfo(asNamespace(pkgname), "path")
    if (!is.character(pkg_dir) || length(pkg_dir) < 1L || !nzchar(pkg_dir[[1L]])) {
      pkg_dir <- if (file.exists(file.path(libname, "DESCRIPTION"))) {
        libname
      } else {
        file.path(libname, pkgname)
      }
    } else {
      pkg_dir <- pkg_dir[[1L]]
    }
    # Windows resolves the registrar's import of dseams.dll by the
    # process DLL search path. LoadLibrary does not search the
    # registrar's own directory. DLLpath is SetDllDirectory for this
    # load. Unix ignores it.
    capi <- dseams_capi_path(pkg_dir)
    dyn.load(capi, local = TRUE, DLLpath = dirname(capi))
  }
  ns <- asNamespace(pkgname)
  routines <- getDLLRegisteredRoutines(getLoadedDLLs()[["dseams_capi"]])$.Call
  if (length(routines) != length(.capi_syms)) {
    stop(
      "dseams_capi registered ", length(routines),
      " routines, expected ", length(.capi_syms),
      call. = FALSE
    )
  }
  missing <- .capi_syms[!vapply(
    .capi_syms,
    function(name) !is.null(routines[[name]]),
    logical(1)
  )]
  if (length(missing)) {
    stop(
      "C API symbols are missing from dseams_capi: ",
      paste(missing, collapse = ", "),
      call. = FALSE
    )
  }
  capi <- lapply(.capi_syms, function(name) routines[[name]]$address)
  names(capi) <- .capi_syms
  if (environmentIsLocked(ns)) {
    if (!exists(".capi", envir = ns, inherits = FALSE)) {
      stop("namespace is locked and .capi is missing", call. = FALSE)
    }
  } else {
    assign(".capi", capi, envir = ns)
  }
  n <- getOption("dseams.threads")
  if (is.null(n)) {
    limit <- Sys.getenv("_R_CHECK_LIMIT_CORES_", "")
    if (nzchar(limit) && !identical(toupper(limit), "FALSE")) {
      n <- min(2L, get_threads_())
    }
  }
  if (!is.null(n)) {
    set_threads_(as.integer(n))
  }
}
