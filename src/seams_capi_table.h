#ifndef SEAMS_CAPI_TABLE_H_
#define SEAMS_CAPI_TABLE_H_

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
  X(seams_r_density, 4) \
  X(seams_r_directed_hbonds, 8) \
  X(seams_r_domains, 4) \
  X(seams_r_fingerprint, 3) \
  X(seams_r_fingerprint_atoms, 7) \
  X(seams_r_hbond_tcf_curve, 1) \
  X(seams_r_hbond_tcf_fit, 3) \
  X(seams_r_hbond_tcf_new, 4) \
  X(seams_r_hbond_tcf_push, 3) \
  X(seams_r_hbonds, 6) \
  X(seams_r_ids, 1) \
  X(seams_r_knn, 4) \
  X(seams_r_label_name, 1) \
  X(seams_r_monolayer, 4) \
  X(seams_r_neighbours, 4) \
  X(seams_r_pairs, 2) \
  X(seams_r_positions, 1) \
  X(seams_r_prisms, 2) \
  X(seams_r_q4q6, 3) \
  X(seams_r_q6bar, 4) \
  X(seams_r_ql, 5) \
  X(seams_r_rdf, 3) \
  X(seams_r_read, 4) \
  X(seams_r_ring_symmetry_name, 1) \
  X(seams_r_rings, 5) \
  X(seams_r_rings_chordless, 5) \
  X(seams_r_running_cn, 3) \
  X(seams_r_set_atoms, 5) \
  X(seams_r_signature, 4) \
  X(seams_r_signature_edge, 6) \
  X(seams_r_site, 2) \
  X(seams_r_soap, 6) \
  X(seams_r_steinhardt, 4) \
  X(seams_r_system, 0) \
  X(seams_r_system_symmetry, 2) \
  X(seams_r_threads, 1) \
  X(seams_r_types, 1) \
  X(seams_r_vertices, 4) \
  X(seams_r_voronoi, 2)

#endif
