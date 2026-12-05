/* Copyright (c) d-SEAMS developers */
/* .Call shim over include/seams.h. No C++ and no engine headers. */

#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#ifndef SEAMS_STATIC
#include <dlfcn.h>
#endif

#include <R.h>
#include <Rinternals.h>

#include "seams.h"

static seams_system *sys_of(SEXP ext) {
  if (TYPEOF(ext) != EXTPTRSXP) {
    error("system handle");
  }
  seams_system *sys = (seams_system *)R_ExternalPtrAddr(ext);
  if (sys == NULL) {
    error("empty system");
  }
  return sys;
}

static void sys_fin(SEXP ext) {
  seams_system *sys = (seams_system *)R_ExternalPtrAddr(ext);
  if (sys != NULL) {
    seams_system_destroy(sys);
  }
  R_ClearExternalPtr(ext);
}

static void die(const void *handle) {
  const char *text = seams_handle_error(handle);
  error("%s", text == NULL ? "" : text);
}

static void copy_error(const void *handle, char *saved, size_t cap) {
  const char *text = seams_handle_error(handle);
  snprintf(saved, cap, "%s", text == NULL ? "" : text);
}

static SEXP real_n(R_xlen_t n) { return allocVector(REALSXP, n); }

const char *dseams_count_con_frames(const char *path, int *frames) {
  size_t count = 0;
#ifdef SEAMS_STATIC
  const seams_status status = seams_path_nframes(path, &count);
#else
  // The language library exports the same name with a different signature.
  // Resolve the frame counter from the library that owns the stable C API.
  Dl_info info;
  if (!dladdr((const void *)seams_system_create, &info) || !info.dli_fname) {
    return "cannot locate the d-SEAMS C API library";
  }
  void *library = dlopen(info.dli_fname, RTLD_LAZY | RTLD_LOCAL);
  if (!library) {
    return "cannot open the d-SEAMS C API library";
  }
  typedef seams_status (*count_fn)(const char *, size_t *);
  count_fn count_frames = (count_fn)dlsym(library, "seams_path_nframes");
  if (!count_frames) {
    dlclose(library);
    return "the d-SEAMS C API library has no frame counter";
  }
  const seams_status status = count_frames(path, &count);
  dlclose(library);
#endif
  if (status != SEAMS_OK) {
    return seams_last_error_message();
  }
  if (count > INT_MAX) {
    return "frame count exceeds the R integer range";
  }
  *frames = (int)count;
  return NULL;
}

#ifdef SEAMS_STATIC
/* readcon-core counts .con and .convel. The engine counter accepts con. */
extern uintptr_t rkr_count_frames(const char *filename_c);
#endif

const char *dseams_count_convel_frames(const char *path, int *frames) {
  uintptr_t count;
#ifdef SEAMS_STATIC
  count = rkr_count_frames(path);
#else
  /* libseams does not export this symbol. It is in libreadcon_core, which
   * libseams needs, and dlsym on that library searches its dependencies. */
  Dl_info info;
  if (!dladdr((const void *)seams_system_create, &info) || !info.dli_fname) {
    return "cannot locate the d-SEAMS C API library";
  }
  void *library = dlopen(info.dli_fname, RTLD_LAZY | RTLD_LOCAL);
  if (!library) {
    return "cannot open the d-SEAMS C API library";
  }
  typedef uintptr_t (*count_fn)(const char *);
  count_fn count_frames = (count_fn)dlsym(library, "rkr_count_frames");
  if (!count_frames) {
    dlclose(library);
    return "the linked engine has no readcon frame counter";
  }
  count = count_frames(path);
  dlclose(library);
#endif
  if (count == UINTPTR_MAX) {
    return "unreadable trajectory";
  }
  if (count == 0) {
    return "file has no frames";
  }
  if (count > INT_MAX) {
    return "frame count exceeds the R integer range";
  }
  *frames = (int)count;
  return NULL;
}

SEXP seams_r_system(void) {
  seams_system *sys = seams_system_create();
  if (sys == NULL) {
    error("null system");
  }
  SEXP ext = PROTECT(R_MakeExternalPtr(sys, R_NilValue, R_NilValue));
  R_RegisterCFinalizerEx(ext, sys_fin, TRUE);
  UNPROTECT(1);
  return ext;
}

SEXP seams_r_read(SEXP ext, SEXP path, SEXP frame, SEXP type) {
  seams_system *sys = sys_of(ext);
  const char *text = Rf_translateCharUTF8(STRING_ELT(path, 0));
  if (seams_system_read(sys, text, Rf_asInteger(frame), Rf_asInteger(type)) != SEAMS_OK) {
    die(sys);
  }
  return ScalarInteger(seams_system_count(sys));
}

SEXP seams_r_count(SEXP ext) { return ScalarInteger(seams_system_count(sys_of(ext))); }

/* Frame count through the C API. libseams_lang exports seams_path_nframes
 * as a one-argument counter that returns 0 for a readcon file and does
 * not write a count. A direct call from this file binds that symbol when
 * the package is linked against both libraries. dseams_count_con_frames
 * takes the two-argument counter from the library that owns the C API.
 * message receives the engine text and stays valid until the next C API
 * call on this thread. */
int seams_capi_nframes(const char *path, const char **message) {
  int frames = 0;
  const char *err;
  if (path == NULL) {
    if (message != NULL) {
      *message = "path is null";
    }
    return -1;
  }
  err = dseams_count_con_frames(path, &frames);
  if (err != NULL) {
    if (message != NULL) {
      *message = err;
    }
    return -1;
  }
  return frames;
}

/* .convel count. seams_path_nframes accepts the extension con only. */
int seams_capi_convel_frames(const char *path, const char **message) {
  int frames = 0;
  const char *err;
  if (path == NULL) {
    if (message != NULL) {
      *message = "path is null";
    }
    return -1;
  }
  err = dseams_count_convel_frames(path, &frames);
  if (err != NULL) {
    if (message != NULL) {
      *message = err;
    }
    return -1;
  }
  return frames;
}

SEXP seams_r_threads(SEXP n) {
  int threads = Rf_asInteger(n);
  if (seams_set_num_threads(threads) != SEAMS_OK) {
    error("%s", seams_last_error_message());
  }
  return ScalarInteger(seams_get_num_threads());
}

SEXP seams_r_chill(SEXP ext, SEXP cutoff, SEXP type, SEXP graph, SEXP rule) {
  seams_system *sys = sys_of(ext);
  const int n = seams_system_count(sys);
  SEXP labels = PROTECT(allocVector(INTSXP, n));
  SEXP counts = PROTECT(allocVector(INTSXP, 9));
  if (seams_chill(sys, Rf_asReal(cutoff), Rf_asInteger(type), Rf_asInteger(graph), Rf_asInteger(rule),
                  INTEGER(labels), (size_t)n, INTEGER(counts)) != SEAMS_OK) {
    die(sys);
  }
  UNPROTECT(2);
  return counts;
}

SEXP seams_r_steinhardt(SEXP ext, SEXP cutoff, SEXP order, SEXP average) {
  seams_system *sys = sys_of(ext);
  const int n = seams_system_count(sys);
  SEXP ql = PROTECT(real_n(n));
  SEXP bar = PROTECT(real_n(Rf_asInteger(average) ? n : 0));
  if (seams_steinhardt(sys, Rf_asReal(cutoff), 0, Rf_asInteger(order), REAL(ql), (size_t)n,
                       Rf_asInteger(average) ? REAL(bar) : NULL, (size_t)n) != SEAMS_OK) {
    die(sys);
  }
  SEXP out = PROTECT(allocVector(VECSXP, 2));
  SET_VECTOR_ELT(out, 0, ql);
  SET_VECTOR_ELT(out, 1, bar);
  UNPROTECT(3);
  return out;
}

SEXP seams_r_cages(SEXP ext, SEXP cutoff, SEXP graph, SEXP k, SEXP complete) {
  seams_system *sys = sys_of(ext);
  seams_cage_set *cages = NULL;
  if (seams_cages(sys, Rf_asReal(cutoff), 0, Rf_asInteger(graph), Rf_asInteger(k),
                  Rf_asInteger(complete), &cages) != SEAMS_OK) {
    die(sys);
  }
  int n_hex = 0, n_cubic = 0, n_water = 0, n_both = 0;
  const int code = seams_cages_counts(cages, &n_hex, &n_cubic, &n_water, &n_both);
  char saved[512];
  if (code != SEAMS_OK) {
    copy_error(cages, saved, sizeof(saved));
  }
  seams_cages_destroy(cages);
  if (code != SEAMS_OK) {
    error("%s", saved);
  }
  SEXP out = PROTECT(allocVector(INTSXP, 4));
  INTEGER(out)[0] = n_hex;
  INTEGER(out)[1] = n_cubic;
  INTEGER(out)[2] = n_water;
  INTEGER(out)[3] = n_both;
  UNPROTECT(1);
  return out;
}

SEXP seams_r_signature(SEXP ext, SEXP cutoff, SEXP graph, SEXP spec) {
  seams_system *sys = sys_of(ext);
  size_t n_cages = 0, n_atoms = 0;
  if (seams_signature_cages(sys, Rf_asReal(cutoff), 0, Rf_asInteger(graph),
                            Rf_translateCharUTF8(STRING_ELT(spec, 0)), &n_cages, &n_atoms) != SEAMS_OK) {
    die(sys);
  }
  SEXP out = PROTECT(allocVector(INTSXP, 2));
  INTEGER(out)[0] = (int)n_cages;
  INTEGER(out)[1] = (int)n_atoms;
  UNPROTECT(1);
  return out;
}

SEXP seams_r_knn(SEXP ext, SEXP k, SEXP cutoff, SEXP mutual) {
  seams_system *sys = sys_of(ext);
  seams_neighbours *nb = NULL;
  if (seams_neighbours_knn(sys, Rf_asInteger(k), Rf_asReal(cutoff), 0, Rf_asInteger(mutual), &nb) !=
      SEAMS_OK) {
    die(sys);
  }
  size_t n_offsets = 0, nnz = 0;
  const int code = seams_neighbours_copy(nb, NULL, 0, &n_offsets, NULL, 0, &nnz);
  char saved[512];
  if (code != SEAMS_OK) {
    copy_error(nb, saved, sizeof(saved));
  }
  seams_neighbours_destroy(nb);
  if (code != SEAMS_OK) {
    error("%s", saved);
  }
  return ScalarInteger((int)nnz);
}

SEXP seams_r_rdf(SEXP ext, SEXP rmax, SEXP bins) {
  seams_system *sys = sys_of(ext);
  size_t n_out = 0;
  double volume = 0.0;
  if (seams_rdf(sys, Rf_asReal(rmax), Rf_asInteger(bins), 0, 0, NULL, NULL, NULL, 0, &n_out,
                &volume) != SEAMS_OK) {
    die(sys);
  }
  SEXP radius = PROTECT(real_n((R_xlen_t)n_out));
  SEXP g = PROTECT(real_n((R_xlen_t)n_out));
  if (seams_rdf(sys, Rf_asReal(rmax), Rf_asInteger(bins), 0, 0, REAL(radius), REAL(g), NULL, n_out,
                &n_out, NULL) != SEAMS_OK) {
    die(sys);
  }
  SEXP vol = PROTECT(ScalarReal(volume));
  SEXP out = PROTECT(allocVector(VECSXP, 3));
  SET_VECTOR_ELT(out, 0, radius);
  SET_VECTOR_ELT(out, 1, g);
  SET_VECTOR_ELT(out, 2, vol);
  UNPROTECT(4);
  return out;
}

SEXP seams_r_running_cn(SEXP ext, SEXP rmax, SEXP bins) {
  seams_system *sys = sys_of(ext);
  size_t n_out = 0;
  if (seams_running_cn(sys, Rf_asReal(rmax), Rf_asInteger(bins), 0, 0, NULL, NULL, 0, &n_out) !=
      SEAMS_OK) {
    die(sys);
  }
  SEXP radius = PROTECT(real_n((R_xlen_t)n_out));
  SEXP cn = PROTECT(real_n((R_xlen_t)n_out));
  if (seams_running_cn(sys, Rf_asReal(rmax), Rf_asInteger(bins), 0, 0, REAL(radius), REAL(cn), n_out,
                       &n_out) != SEAMS_OK) {
    die(sys);
  }
  UNPROTECT(2);
  return cn;
}

SEXP seams_r_coordination(SEXP ext, SEXP rmax, SEXP bins) {
  seams_system *sys = sys_of(ext);
  double cn = 0.0;
  if (seams_coordination(sys, Rf_asReal(rmax), Rf_asInteger(bins), 0, 0, &cn) != SEAMS_OK) {
    die(sys);
  }
  return ScalarReal(cn);
}

SEXP seams_r_hbonds(SEXP ext, SEXP cutoff, SEXP oxygen, SEXP hydrogen, SEXP dist, SEXP angle) {
  seams_system *sys = sys_of(ext);
  int n_bonds = 0;
  if (seams_hbonds(sys, Rf_asReal(cutoff), Rf_asInteger(oxygen), Rf_asInteger(hydrogen),
                   Rf_asReal(dist), Rf_asReal(angle), &n_bonds) != SEAMS_OK) {
    die(sys);
  }
  return ScalarInteger(n_bonds);
}

SEXP seams_r_directed_hbonds(SEXP ext, SEXP donors, SEXP acceptors, SEXP hydrogen,
                            SEXP cutoff, SEXP dist, SEXP angle, SEXP exclude_same_mol) {
  seams_system *sys = sys_of(ext);
  const double pair = Rf_asReal(cutoff), ah = Rf_asReal(dist), deg = Rf_asReal(angle);
  const int h = Rf_asInteger(hydrogen), exclude = Rf_asLogical(exclude_same_mol);
  const size_t nd = (size_t)XLENGTH(donors), na = (size_t)XLENGTH(acceptors);
  const int *d = INTEGER(donors), *a = INTEGER(acceptors);
  size_t n = 0, natoms = 0;
  if (seams_directed_hbonds(sys, pair, ah, deg, d, nd, a, na, h, exclude, NULL,
                            0, &n) != SEAMS_OK ||
      seams_system_natoms(sys, &natoms) != SEAMS_OK) {
    die(sys);
  }
  if (n > INT_MAX || natoms > INT_MAX) {
    error("directed hydrogen bonds exceed the R row limit");
  }
  seams_directed_hbond *edges =
      (seams_directed_hbond *)R_alloc(n, sizeof(seams_directed_hbond));
  for (size_t i = 0; i < n; ++i) {
    edges[i].size = sizeof(seams_directed_hbond);
  }
  int *ids = (int *)R_alloc(natoms, sizeof(int));
  if (n && (seams_directed_hbonds(sys, pair, ah, deg, d, nd, a, na, h, exclude,
                                 edges, n, &n) != SEAMS_OK ||
            seams_system_ids(sys, ids, natoms) != SEAMS_OK)) {
    die(sys);
  }
  SEXP out = PROTECT(allocVector(VECSXP, 6));
  for (int j = 0; j < 6; ++j) {
    SET_VECTOR_ELT(out, j, allocVector(j < 3 ? INTSXP : REALSXP, (R_xlen_t)n));
  }
  int *don = INTEGER(VECTOR_ELT(out, 0)), *hyd = INTEGER(VECTOR_ELT(out, 1)),
      *acc = INTEGER(VECTOR_ELT(out, 2));
  double *d_da = REAL(VECTOR_ELT(out, 3)), *d_ah = REAL(VECTOR_ELT(out, 4)),
         *angles = REAL(VECTOR_ELT(out, 5));
  for (size_t i = 0; i < n; ++i) {
    if (edges[i].donor >= natoms || edges[i].hydrogen >= natoms ||
        edges[i].acceptor >= natoms) {
      error("directed hydrogen bond has an invalid frame index");
    }
    don[i] = ids[edges[i].donor];
    hyd[i] = ids[edges[i].hydrogen];
    acc[i] = ids[edges[i].acceptor];
    d_da[i] = edges[i].d_DA;
    d_ah[i] = edges[i].d_AH;
    angles[i] = edges[i].angle;
  }
  UNPROTECT(1);
  return out;
}

static seams_hbond_tcf *tcf_of(SEXP ext) {
  if (TYPEOF(ext) != EXTPTRSXP ||
      R_ExternalPtrTag(ext) != install("dseams_hbond_tcf") ||
      R_ExternalPtrAddr(ext) == NULL) {
    error("invalid hydrogen-bond lifetime handle");
  }
  return (seams_hbond_tcf *)R_ExternalPtrAddr(ext);
}

static void tcf_fin(SEXP ext) {
  seams_hbond_tcf_destroy((seams_hbond_tcf *)R_ExternalPtrAddr(ext));
  R_ClearExternalPtr(ext);
}

SEXP seams_r_hbond_tcf_new(SEXP max_lag, SEXP stride, SEXP dt, SEXP directed) {
  const int lag = Rf_asInteger(max_lag), step = Rf_asInteger(stride);
  const int direction = Rf_asLogical(directed);
  if (lag < 0 || step < 1 || (direction != 0 && direction != 1)) {
    error("invalid lag, origin stride, or direction");
  }
  SEXP ext = PROTECT(R_MakeExternalPtr(NULL, install("dseams_hbond_tcf"), R_NilValue));
  R_RegisterCFinalizerEx(ext, tcf_fin, TRUE);
  seams_hbond_tcf *tcf = NULL;
  const seams_status status =
      seams_hbond_tcf_create((size_t)lag, (size_t)step, Rf_asReal(dt), direction, &tcf);
  R_SetExternalPtrAddr(ext, tcf);
  if (status != SEAMS_OK) {
    die(tcf);
  }
  UNPROTECT(1);
  return ext;
}

SEXP seams_r_hbond_tcf_push(SEXP ext, SEXP donors, SEXP acceptors) {
  seams_hbond_tcf *tcf = tcf_of(ext);
  if (TYPEOF(donors) != INTSXP || TYPEOF(acceptors) != INTSXP ||
      XLENGTH(donors) != XLENGTH(acceptors)) {
    error("donors and acceptors must be equal-length integer vectors");
  }
  if (seams_hbond_tcf_push(tcf, INTEGER(donors), INTEGER(acceptors),
                           (size_t)XLENGTH(donors)) != SEAMS_OK) {
    die(tcf);
  }
  return R_NilValue;
}

SEXP seams_r_hbond_tcf_curve(SEXP ext) {
  seams_hbond_tcf *tcf = tcf_of(ext);
  size_t n = 0;
  if (seams_hbond_tcf_curve(tcf, NULL, NULL, NULL, NULL, 0, &n) != SEAMS_OK) {
    die(tcf);
  }
  if (n > INT_MAX) {
    error("hydrogen-bond curve exceeds the R row limit");
  }
  size_t *origins = (size_t *)R_alloc(n, sizeof(size_t));
  SEXP out = PROTECT(allocVector(VECSXP, 4));
  for (int j = 0; j < 4; ++j) {
    SET_VECTOR_ELT(out, j, real_n((R_xlen_t)n));
  }
  if (seams_hbond_tcf_curve(tcf, REAL(VECTOR_ELT(out, 0)), REAL(VECTOR_ELT(out, 1)),
                           REAL(VECTOR_ELT(out, 2)), origins, n, &n) != SEAMS_OK) {
    die(tcf);
  }
  double *counts = REAL(VECTOR_ELT(out, 3));
  for (size_t i = 0; i < n; ++i) {
    counts[i] = (double)origins[i];
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_density(SEXP ext, SEXP type, SEXP bins, SEXP axis) {
  seams_system *sys = sys_of(ext);
  size_t n_out = 0;
  if (seams_density_axis(sys, Rf_asInteger(type), Rf_asInteger(bins), Rf_asInteger(axis), NULL, NULL,
                         0, &n_out) != SEAMS_OK) {
    die(sys);
  }
  SEXP z = PROTECT(real_n((R_xlen_t)n_out));
  SEXP rho = PROTECT(real_n((R_xlen_t)n_out));
  if (seams_density_axis(sys, Rf_asInteger(type), Rf_asInteger(bins), Rf_asInteger(axis), REAL(z),
                         REAL(rho), n_out, &n_out) != SEAMS_OK) {
    die(sys);
  }
  UNPROTECT(2);
  return rho;
}

SEXP seams_r_fingerprint(SEXP ext, SEXP cutoff, SEXP hops) {
  seams_system *sys = sys_of(ext);
  seams_topo *fp = NULL;
  if (seams_fingerprint(sys, Rf_asReal(cutoff), 0, 4, SEAMS_GRAPH_CUTOFF, Rf_asInteger(hops), 0,
                        &fp) != SEAMS_OK) {
    die(sys);
  }
  size_t n_out = 0;
  int counts[13] = {0};
  int code = seams_fingerprint_key(fp, NULL, 0, &n_out);
  if (code == SEAMS_OK) {
    code = seams_fingerprint_rings(fp, counts, 13);
  }
  char saved[512];
  if (code != SEAMS_OK) {
    copy_error(fp, saved, sizeof(saved));
  }
  seams_fingerprint_destroy(fp);
  if (code != SEAMS_OK) {
    error("%s", saved);
  }
  int ring_sum = 0;
  for (int i = 0; i < 13; ++i) {
    ring_sum += counts[i];
  }
  SEXP out = PROTECT(allocVector(INTSXP, 2));
  INTEGER(out)[0] = (int)n_out;
  INTEGER(out)[1] = ring_sum;
  UNPROTECT(1);
  return out;
}

SEXP seams_r_pairs(SEXP ext, SEXP spec) {
  seams_system *sys = sys_of(ext);
  size_t n_pairs = 0;
  int n_cation = 0, n_anion = 0;
  if (seams_contact_pairs(sys, Rf_translateCharUTF8(STRING_ELT(spec, 0)), &n_pairs, &n_cation,
                          &n_anion) != SEAMS_OK) {
    die(sys);
  }
  SEXP out = PROTECT(allocVector(INTSXP, 3));
  INTEGER(out)[0] = (int)n_pairs;
  INTEGER(out)[1] = n_cation;
  INTEGER(out)[2] = n_anion;
  UNPROTECT(1);
  return out;
}

SEXP seams_r_domains(SEXP ext, SEXP cutoff, SEXP spec, SEXP subset) {
  seams_system *sys = sys_of(ext);
  int n_subset = 0, largest = 0;
  double percolation = 0.0;
  if (seams_domains(sys, Rf_asReal(cutoff), Rf_translateCharUTF8(STRING_ELT(spec, 0)),
                    Rf_asInteger(subset), &n_subset, &largest, &percolation) != SEAMS_OK) {
    die(sys);
  }
  SEXP out = PROTECT(real_n(3));
  REAL(out)[0] = n_subset;
  REAL(out)[1] = largest;
  REAL(out)[2] = percolation;
  UNPROTECT(1);
  return out;
}

SEXP seams_r_prisms(SEXP ext, SEXP cutoff) {
  seams_system *sys = sys_of(ext);
  SEXP perfect = PROTECT(allocVector(INTSXP, 7));
  SEXP imperfect = PROTECT(allocVector(INTSXP, 7));
  if (seams_prisms(sys, Rf_asReal(cutoff), 0, INTEGER(perfect), INTEGER(imperfect), 7) != SEAMS_OK) {
    die(sys);
  }
  UNPROTECT(2);
  return perfect;
}

SEXP seams_r_monolayer(SEXP ext, SEXP cutoff, SEXP depth, SEXP area) {
  seams_system *sys = sys_of(ext);
  const int max_depth = Rf_asInteger(depth);
  SEXP counts = PROTECT(allocVector(INTSXP, max_depth + 1));
  if (seams_monolayer(sys, Rf_asReal(cutoff), 0, max_depth, Rf_asReal(area), INTEGER(counts),
                      (size_t)(max_depth + 1)) != SEAMS_OK) {
    die(sys);
  }
  UNPROTECT(1);
  return counts;
}

SEXP seams_r_vertices(SEXP ext, SEXP cutoff, SEXP depth, SEXP index) {
  seams_system *sys = sys_of(ext);
  seams_rings *rings = NULL;
  if (seams_rings_find(sys, Rf_asReal(cutoff), 0, SEAMS_GRAPH_CUTOFF, Rf_asInteger(depth), &rings) !=
      SEAMS_OK) {
    die(sys);
  }
  size_t n_out = 0;
  int code = seams_rings_vertices(rings, Rf_asInteger(index), NULL, 0, &n_out);
  SEXP atoms = PROTECT(allocVector(INTSXP, (R_xlen_t)n_out));
  if (code == SEAMS_OK) {
    code = seams_rings_vertices(rings, Rf_asInteger(index), INTEGER(atoms), n_out, &n_out);
  }
  char saved[512];
  if (code != SEAMS_OK) {
    copy_error(rings, saved, sizeof(saved));
  }
  seams_rings_destroy(rings);
  if (code != SEAMS_OK) {
    error("%s", saved);
  }
  UNPROTECT(1);
  return atoms;
}

SEXP seams_r_site(SEXP ext, SEXP spec) {
  seams_system *sys = sys_of(ext);
  const int n = seams_system_count(sys);
  SEXP kinds = PROTECT(allocVector(INTSXP, n));
  if (seams_site_table(sys, Rf_translateCharUTF8(STRING_ELT(spec, 0)), INTEGER(kinds), (size_t)n) !=
      SEAMS_OK) {
    die(sys);
  }
  UNPROTECT(1);
  return kinds;
}
