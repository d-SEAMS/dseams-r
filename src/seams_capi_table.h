#ifndef SEAMS_CAPI_TABLE_H_
#define SEAMS_CAPI_TABLE_H_

#include <Rinternals.h>

/* Name and arity of each seams_r_* routine. The main library publishes
   these with R_RegisterCCallable. dseams_capi expands the same list,
   links each symbol from the main library, and registers it. */
#define SEAMS_R_CALLS(X)  \
  X(seams_r_box, 1) \
  X(seams_r_brine, 6) \
  X(seams_r_cages, 5) \
  X(seams_r_cages_labels, 6) \
  X(seams_r_capi_info, 0) \
  X(seams_r_chill, 5) \
  X(seams_r_coordination, 3) \
  X(seams_r_count, 1) \
  X(seams_r_coverage, 4) \
  X(seams_r_cv_clause, 7) \
  X(seams_r_cv_needs_rebuild, 2) \
  X(seams_r_cv_new, 2) \
  X(seams_r_cv_rebuild, 5) \
  X(seams_r_cv_states, 3) \
  X(seams_r_cv_topology, 1) \
  X(seams_r_cv_value, 5) \
  X(seams_r_density, 4) \
  X(seams_r_density_line, 7) \
  X(seams_r_directed_hbonds, 8) \
  X(seams_r_domains, 4) \
  X(seams_r_fingerprint, 3) \
  X(seams_r_fingerprint_atoms, 7) \
  X(seams_r_hbond_edges, 6) \
  X(seams_r_hbond_tcf_curve, 1) \
  X(seams_r_hbond_tcf_fit, 3) \
  X(seams_r_hbond_tcf_new, 4) \
  X(seams_r_hbond_tcf_push, 3) \
  X(seams_r_hbonds, 6) \
  X(seams_r_host_guest, 4) \
  X(seams_r_ids, 1) \
  X(seams_r_knn, 4) \
  X(seams_r_label_name, 1) \
  X(seams_r_local_order, 5) \
  X(seams_r_molecule_centres, 3) \
  X(seams_r_molecule_dipoles, 3) \
  X(seams_r_mols, 1) \
  X(seams_r_monolayer, 4) \
  X(seams_r_msd_curve, 1) \
  X(seams_r_msd_fit, 3) \
  X(seams_r_msd_new, 5) \
  X(seams_r_msd_push, 3) \
  X(seams_r_neighbours, 4) \
  X(seams_r_orientation_order, 2) \
  X(seams_r_pairs, 2) \
  X(seams_r_pore_frame, 5) \
  X(seams_r_pore_profiles, 10) \
  X(seams_r_positions, 1) \
  X(seams_r_prisms, 2) \
  X(seams_r_q4q6, 3) \
  X(seams_r_q6bar, 4) \
  X(seams_r_ql, 5) \
  X(seams_r_quenched, 4) \
  X(seams_r_rdf, 3) \
  X(seams_r_read, 4) \
  X(seams_r_reorient_curve, 1) \
  X(seams_r_reorient_fit, 3) \
  X(seams_r_reorient_new, 4) \
  X(seams_r_reorient_push, 2) \
  X(seams_r_ring_symmetry_name, 1) \
  X(seams_r_rings, 5) \
  X(seams_r_rings_chordless, 5) \
  X(seams_r_rings_winding, 6) \
  X(seams_r_running_cn, 3) \
  X(seams_r_set_atoms, 5) \
  X(seams_r_set_mols, 2) \
  X(seams_r_set_positions, 3) \
  X(seams_r_signature, 4) \
  X(seams_r_signature_edge, 6) \
  X(seams_r_site, 2) \
  X(seams_r_soap, 6) \
  X(seams_r_stage_positions, 2) \
  X(seams_r_steinhardt, 4) \
  X(seams_r_switch, 2) \
  X(seams_r_system, 0) \
  X(seams_r_system_symmetry, 2) \
  X(seams_r_threads, 1) \
  X(seams_r_types, 1) \
  X(seams_r_unwrap, 2) \
  X(seams_r_unwrap_centres, 4) \
  X(seams_r_vertices, 4) \
  X(seams_r_voronoi, 3) \
  X(seams_r_water_vectors, 3)

/* A prototype for each row, so the compiler compares the arity here with the body. */
#define SEAMS_R_ARGS_0 void
#define SEAMS_R_ARGS_1 SEXP
#define SEAMS_R_ARGS_2 SEAMS_R_ARGS_1, SEXP
#define SEAMS_R_ARGS_3 SEAMS_R_ARGS_2, SEXP
#define SEAMS_R_ARGS_4 SEAMS_R_ARGS_3, SEXP
#define SEAMS_R_ARGS_5 SEAMS_R_ARGS_4, SEXP
#define SEAMS_R_ARGS_6 SEAMS_R_ARGS_5, SEXP
#define SEAMS_R_ARGS_7 SEAMS_R_ARGS_6, SEXP
#define SEAMS_R_ARGS_8 SEAMS_R_ARGS_7, SEXP
#define SEAMS_R_ARGS_9 SEAMS_R_ARGS_8, SEXP
#define SEAMS_R_ARGS_10 SEAMS_R_ARGS_9, SEXP
#define SEAMS_R_DECL(name, n) SEXP name(SEAMS_R_ARGS_##n);
SEAMS_R_CALLS(SEAMS_R_DECL)
#undef SEAMS_R_DECL

#endif
