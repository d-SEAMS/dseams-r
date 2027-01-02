/* Copyright (c) d-SEAMS developers */
/* .Call shim over include/seams.h. No C++ and no engine headers. */

#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <R.h>
#include <Rinternals.h>
#include <R_ext/Rdynload.h>

#include "seams.h"
#include "seams_capi_table.h"
#include "seams_r.h"
#include "readcon-core.h"

seams_system *dseams_sys_of(SEXP ext) {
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

void dseams_die(const void *handle) {
  const char *text = handle == NULL ? seams_last_error_message() : seams_handle_error(handle);
  error("%s", text == NULL ? "" : text);
}

static void copy_error(const void *handle, char *saved, size_t cap) {
  const char *text = seams_handle_error(handle);
  snprintf(saved, cap, "%s", text == NULL ? "" : text);
}

static SEXP real_n(R_xlen_t n) { return allocVector(REALSXP, n); }

/* A native handle acquired before allocVector, allocMatrix, mkString,
   or mkChar. Those allocators longjmp and skip every free written
   after them. native_cleanup releases the handle on that longjmp and
   on the normal return, so the body must not destroy it. R_alloc and
   S_alloc scratch dies with the .Call, including on the same longjmp. */
enum { NATIVE_CAGES = 1, NATIVE_NEIGHBOURS, NATIVE_RINGS, NATIVE_FINGERPRINT, NATIVE_BRINE };

typedef struct {
  int kind;
  void *handle;
  int code;
  int nprot;
  char saved[512];
} native_slot;

static void native_cleanup(void *data, Rboolean jump) {
  native_slot *slot = (native_slot *)data;
  (void)jump;
  if (slot->handle == NULL) {
    return;
  }
  switch (slot->kind) {
  case NATIVE_CAGES:
    seams_cages_destroy((seams_cage_set *)slot->handle);
    break;
  case NATIVE_NEIGHBOURS:
    seams_neighbours_destroy((seams_neighbours *)slot->handle);
    break;
  case NATIVE_RINGS:
    seams_rings_destroy((seams_rings *)slot->handle);
    break;
  case NATIVE_FINGERPRINT:
    seams_fingerprint_destroy((seams_topo *)slot->handle);
    break;
  case NATIVE_BRINE:
    seams_brine_destroy((seams_brine *)slot->handle);
    break;
  default:
    break;
  }
  slot->handle = NULL;
}

static SEXP keep(native_slot *slot, SEXP obj) {
  PROTECT(obj);
  slot->nprot++;
  return obj;
}

static SEXP end_alloc(native_slot *slot, SEXP out) {
  if (slot->nprot > 0) {
    UNPROTECT(slot->nprot);
    slot->nprot = 0;
  }
  return out;
}

static void remember_error(native_slot *slot, const void *handle, int code) {
  slot->code = code;
  if (code != SEAMS_OK) {
    copy_error(handle, slot->saved, sizeof(slot->saved));
  }
}

/* cont is the caller's protected R_MakeUnwindCont(). work begins with
   a native_slot. The continuation is allocated before the native
   handle, so creating it cannot leak that handle. */
static SEXP call_guard(SEXP (*body)(void *), void *work, SEXP cont) {
  native_slot *slot = (native_slot *)work;
  SEXP out = R_UnwindProtect(body, work, native_cleanup, work, cont);
  UNPROTECT(1);
  if (slot->code != SEAMS_OK) {
    error("%s", slot->saved);
  }
  return out;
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
  seams_system *sys = dseams_sys_of(ext);
  const char *text = Rf_translateCharUTF8(STRING_ELT(path, 0));
  if (seams_system_read(sys, text, Rf_asInteger(frame), Rf_asInteger(type)) != SEAMS_OK) {
    dseams_die(sys);
  }
  return ScalarInteger(seams_system_count(sys));
}

SEXP seams_r_count(SEXP ext) { return ScalarInteger(seams_system_count(dseams_sys_of(ext))); }

/* CON and convel share the reader's public frame-count ABI. */
int dseams_readcon_nframes(const char *path, const char **message) {
  const char *err = NULL;
  uintptr_t count = 0;
  if (path == NULL) {
    err = "path is null";
  } else {
    count = rkr_count_frames(path);
    if (count == UINTPTR_MAX) {
      err = "unreadable trajectory";
    } else if (count == 0) {
      err = "file has no frames";
    } else if (count > INT_MAX) {
      err = "frame count exceeds the R integer range";
    }
  }
  if (message != NULL) {
    *message = err;
  }
  return err == NULL ? (int)count : -1;
}

SEXP seams_r_threads(SEXP n) {
  int threads = Rf_asInteger(n);
  if (seams_set_num_threads(threads) != SEAMS_OK) {
    error("%s", seams_last_error_message());
  }
  return ScalarInteger(seams_get_num_threads());
}

SEXP seams_r_chill(SEXP ext, SEXP cutoff, SEXP type, SEXP graph, SEXP rule) {
  seams_system *sys = dseams_sys_of(ext);
  const int n = seams_system_count(sys);
  SEXP labels = PROTECT(allocVector(INTSXP, n));
  SEXP counts = PROTECT(allocVector(INTSXP, 9));
  if (seams_chill(sys, Rf_asReal(cutoff), Rf_asInteger(type), Rf_asInteger(graph), Rf_asInteger(rule),
                  INTEGER(labels), (size_t)n, INTEGER(counts)) != SEAMS_OK) {
    dseams_die(sys);
  }
  UNPROTECT(2);
  return counts;
}

SEXP seams_r_steinhardt(SEXP ext, SEXP cutoff, SEXP order, SEXP average) {
  seams_system *sys = dseams_sys_of(ext);
  const int n = seams_system_count(sys);
  SEXP ql = PROTECT(real_n(n));
  SEXP bar = PROTECT(real_n(Rf_asInteger(average) ? n : 0));
  if (seams_steinhardt(sys, Rf_asReal(cutoff), 0, Rf_asInteger(order), REAL(ql), (size_t)n,
                       Rf_asInteger(average) ? REAL(bar) : NULL, (size_t)n) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP out = PROTECT(allocVector(VECSXP, 2));
  SET_VECTOR_ELT(out, 0, ql);
  SET_VECTOR_ELT(out, 1, bar);
  UNPROTECT(3);
  return out;
}

SEXP seams_r_cages(SEXP ext, SEXP cutoff, SEXP graph, SEXP k, SEXP complete) {
  seams_system *sys = dseams_sys_of(ext);
  seams_cage_set *cages = NULL;
  if (seams_cages(sys, Rf_asReal(cutoff), 0, Rf_asInteger(graph), Rf_asInteger(k),
                  Rf_asInteger(complete), &cages) != SEAMS_OK) {
    dseams_die(sys);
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
  seams_system *sys = dseams_sys_of(ext);
  size_t n_cages = 0, n_atoms = 0;
  if (seams_signature_cages(sys, Rf_asReal(cutoff), 0, Rf_asInteger(graph),
                            Rf_translateCharUTF8(STRING_ELT(spec, 0)), &n_cages, &n_atoms) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP out = PROTECT(allocVector(INTSXP, 2));
  INTEGER(out)[0] = (int)n_cages;
  INTEGER(out)[1] = (int)n_atoms;
  UNPROTECT(1);
  return out;
}

SEXP seams_r_knn(SEXP ext, SEXP k, SEXP cutoff, SEXP mutual) {
  seams_system *sys = dseams_sys_of(ext);
  seams_neighbours *nb = NULL;
  if (seams_neighbours_knn(sys, Rf_asInteger(k), Rf_asReal(cutoff), 0, Rf_asInteger(mutual), &nb) !=
      SEAMS_OK) {
    dseams_die(sys);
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
  seams_system *sys = dseams_sys_of(ext);
  const double rmax_v = Rf_asReal(rmax);
  const int bins_v = Rf_asInteger(bins);
  size_t n_out = 0;
  double volume = 0.0;
  if (bins_v > 0) {
    const size_t cap = (size_t)bins_v;
    SEXP radius = PROTECT(real_n((R_xlen_t)cap));
    SEXP g = PROTECT(real_n((R_xlen_t)cap));
    if (seams_rdf(sys, rmax_v, bins_v, 0, 0, REAL(radius), REAL(g), NULL, cap, &n_out, &volume) !=
        SEAMS_OK) {
      dseams_die(sys);
    }
    if (n_out != cap) {
      radius = PROTECT(Rf_lengthgets(radius, (R_xlen_t)n_out));
      g = PROTECT(Rf_lengthgets(g, (R_xlen_t)n_out));
      SEXP vol = PROTECT(ScalarReal(volume));
      SEXP out = PROTECT(allocVector(VECSXP, 3));
      SET_VECTOR_ELT(out, 0, radius);
      SET_VECTOR_ELT(out, 1, g);
      SET_VECTOR_ELT(out, 2, vol);
      UNPROTECT(6);
      return out;
    }
    SEXP vol = PROTECT(ScalarReal(volume));
    SEXP out = PROTECT(allocVector(VECSXP, 3));
    SET_VECTOR_ELT(out, 0, radius);
    SET_VECTOR_ELT(out, 1, g);
    SET_VECTOR_ELT(out, 2, vol);
    UNPROTECT(4);
    return out;
  }
  if (seams_rdf(sys, rmax_v, bins_v, 0, 0, NULL, NULL, NULL, 0, &n_out, &volume) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP radius = PROTECT(real_n((R_xlen_t)n_out));
  SEXP g = PROTECT(real_n((R_xlen_t)n_out));
  if (seams_rdf(sys, rmax_v, bins_v, 0, 0, REAL(radius), REAL(g), NULL, n_out, &n_out, NULL) !=
      SEAMS_OK) {
    dseams_die(sys);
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
  seams_system *sys = dseams_sys_of(ext);
  const double rmax_v = Rf_asReal(rmax);
  const int bins_v = Rf_asInteger(bins);
  size_t n_out = 0;
  if (bins_v > 0) {
    const size_t cap = (size_t)bins_v;
    SEXP radius = PROTECT(real_n((R_xlen_t)cap));
    SEXP cn = PROTECT(real_n((R_xlen_t)cap));
    if (seams_running_cn(sys, rmax_v, bins_v, 0, 0, REAL(radius), REAL(cn), cap, &n_out) !=
        SEAMS_OK) {
      dseams_die(sys);
    }
    if (n_out != cap) {
      cn = PROTECT(Rf_lengthgets(cn, (R_xlen_t)n_out));
      UNPROTECT(3);
      return cn;
    }
    UNPROTECT(2);
    return cn;
  }
  if (seams_running_cn(sys, rmax_v, bins_v, 0, 0, NULL, NULL, 0, &n_out) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP radius = PROTECT(real_n((R_xlen_t)n_out));
  SEXP cn = PROTECT(real_n((R_xlen_t)n_out));
  if (seams_running_cn(sys, rmax_v, bins_v, 0, 0, REAL(radius), REAL(cn), n_out, &n_out) !=
      SEAMS_OK) {
    dseams_die(sys);
  }
  UNPROTECT(2);
  return cn;
}

SEXP seams_r_coordination(SEXP ext, SEXP rmax, SEXP bins) {
  seams_system *sys = dseams_sys_of(ext);
  double cn = 0.0;
  if (seams_coordination(sys, Rf_asReal(rmax), Rf_asInteger(bins), 0, 0, &cn) != SEAMS_OK) {
    dseams_die(sys);
  }
  return ScalarReal(cn);
}

SEXP seams_r_hbonds(SEXP ext, SEXP cutoff, SEXP oxygen, SEXP hydrogen, SEXP dist, SEXP angle) {
  seams_system *sys = dseams_sys_of(ext);
  int n_bonds = 0;
  if (seams_hbonds(sys, Rf_asReal(cutoff), Rf_asInteger(oxygen), Rf_asInteger(hydrogen),
                   Rf_asReal(dist), Rf_asReal(angle), &n_bonds) != SEAMS_OK) {
    dseams_die(sys);
  }
  return ScalarInteger(n_bonds);
}

SEXP seams_r_directed_hbonds(SEXP ext, SEXP donors, SEXP acceptors, SEXP hydrogen,
                            SEXP cutoff, SEXP dist, SEXP angle, SEXP exclude_same_mol) {
  seams_system *sys = dseams_sys_of(ext);
  const double pair = Rf_asReal(cutoff), ah = Rf_asReal(dist), deg = Rf_asReal(angle);
  const int h = Rf_asInteger(hydrogen), exclude = Rf_asLogical(exclude_same_mol);
  const size_t nd = (size_t)XLENGTH(donors), na = (size_t)XLENGTH(acceptors);
  const int *d = INTEGER(donors), *a = INTEGER(acceptors);
  size_t n = 0, natoms = 0;
  if (seams_directed_hbonds(sys, pair, ah, deg, d, nd, a, na, h, exclude, NULL,
                            0, &n) != SEAMS_OK ||
      seams_system_natoms(sys, &natoms) != SEAMS_OK) {
    dseams_die(sys);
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
    dseams_die(sys);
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
    dseams_die(tcf);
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
    dseams_die(tcf);
  }
  return R_NilValue;
}

SEXP seams_r_hbond_tcf_curve(SEXP ext) {
  seams_hbond_tcf *tcf = tcf_of(ext);
  size_t n = 0;
  if (seams_hbond_tcf_curve(tcf, NULL, NULL, NULL, NULL, 0, &n) != SEAMS_OK) {
    dseams_die(tcf);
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
    dseams_die(tcf);
  }
  double *counts = REAL(VECTOR_ELT(out, 3));
  for (size_t i = 0; i < n; ++i) {
    counts[i] = (double)origins[i];
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_hbond_tcf_fit(SEXP ext, SEXP t_start, SEXP t_end) {
  seams_hbond_tcf *tcf = tcf_of(ext);
  double tau_c_int = 0.0, tau_c_exp = 0.0, tau_s_int = 0.0, tau_s_exp = 0.0;
  if (seams_hbond_tcf_fit(tcf, Rf_asReal(t_start), Rf_asReal(t_end),
                          &tau_c_int, &tau_c_exp, &tau_s_int, &tau_s_exp) != SEAMS_OK) {
    dseams_die(tcf);
  }
  SEXP out = PROTECT(real_n(4));
  REAL(out)[0] = tau_c_int;
  REAL(out)[1] = tau_c_exp;
  REAL(out)[2] = tau_s_int;
  REAL(out)[3] = tau_s_exp;
  UNPROTECT(1);
  return out;
}

static void voronoi_fin(SEXP ext) {
  seams_voronoi_destroy((seams_voronoi *)R_ExternalPtrAddr(ext));
  R_ClearExternalPtr(ext);
}

/* Radii give the radical cells, and NULL the ordinary ones. */
SEXP seams_r_voronoi(SEXP ext, SEXP seed, SEXP radii) {
  seams_system *sys = dseams_sys_of(ext);
  if (!isNull(radii) && TYPEOF(radii) != REALSXP) {
    error("radii must be numeric");
  }
  SEXP held = PROTECT(R_MakeExternalPtr(NULL, R_NilValue, R_NilValue));
  R_RegisterCFinalizerEx(held, voronoi_fin, TRUE);
  seams_voronoi *cells = NULL;
  const seams_status status =
      isNull(radii) ? seams_voronoi_find(sys, Rf_asReal(seed), &cells)
                    : seams_voronoi_find_radical(sys, REAL(radii), (size_t)XLENGTH(radii),
                                                 Rf_asReal(seed), &cells);
  R_SetExternalPtrAddr(held, cells);
  if (status != SEAMS_OK) {
    dseams_die(sys);
  }
  seams_voronoi_view view;
  if (seams_voronoi_get_view(cells, &view) != SEAMS_OK) {
    dseams_die(cells);
  }
  if (view.n_sites >= INT_MAX || view.n_faces >= INT_MAX ||
      view.n_vertices > INT_MAX) {
    error("Voronoi geometry exceeds the R row limit");
  }
  SEXP out = PROTECT(allocVector(VECSXP, 8));
  SET_VECTOR_ELT(out, 0, real_n(view.n_sites));
  SET_VECTOR_ELT(out, 1, real_n(view.n_sites));
  SET_VECTOR_ELT(out, 2, allocVector(INTSXP, view.n_sites + 1));
  SET_VECTOR_ELT(out, 3, real_n(view.n_faces));
  SET_VECTOR_ELT(out, 4, allocVector(INTSXP, view.n_faces));
  SET_VECTOR_ELT(out, 5, allocMatrix(INTSXP, (int)view.n_faces, 3));
  SET_VECTOR_ELT(out, 6, allocVector(INTSXP, view.n_faces + 1));
  SET_VECTOR_ELT(out, 7, allocMatrix(REALSXP, (int)view.n_vertices, 3));
  if (view.n_sites) {
    memcpy(REAL(VECTOR_ELT(out, 0)), view.volumes, view.n_sites * sizeof(double));
    memcpy(REAL(VECTOR_ELT(out, 1)), view.surface_areas, view.n_sites * sizeof(double));
  }
  if (view.n_faces) {
    memcpy(REAL(VECTOR_ELT(out, 3)), view.face_areas, view.n_faces * sizeof(double));
  }
  int *site_offsets = INTEGER(VECTOR_ELT(out, 2));
  int *neighbours = INTEGER(VECTOR_ELT(out, 4));
  int *shifts = INTEGER(VECTOR_ELT(out, 5));
  int *face_offsets = INTEGER(VECTOR_ELT(out, 6));
  double *vertices = REAL(VECTOR_ELT(out, 7));
  for (size_t i = 0; i <= view.n_sites; ++i) {
    site_offsets[i] = (int)view.site_offsets[i];
  }
  for (size_t i = 0; i <= view.n_faces; ++i) {
    face_offsets[i] = (int)view.face_offsets[i];
  }
  for (size_t i = 0; i < view.n_faces; ++i) {
    neighbours[i] = view.neighbours[i] + 1;
    for (size_t axis = 0; axis < 3; ++axis) {
      shifts[i + axis * view.n_faces] = view.shifts[3 * i + axis];
    }
  }
  for (size_t i = 0; i < view.n_vertices; ++i) {
    for (size_t axis = 0; axis < 3; ++axis) {
      vertices[i + axis * view.n_vertices] = view.vertex_offsets[3 * i + axis];
    }
  }
  voronoi_fin(held);
  UNPROTECT(2);
  return out;
}

SEXP seams_r_soap(SEXP ext, SEXP n_max, SEXP l_max, SEXP cutoff, SEXP sigma, SEXP route) {
  seams_system *sys = dseams_sys_of(ext);
  const int n = Rf_asInteger(n_max);
  const int l = Rf_asInteger(l_max);
  const double reach = Rf_asReal(cutoff);
  const double width = Rf_asReal(sigma);
  const int path = Rf_asInteger(route);
  size_t entries = 0;
  /* Without an array the call returns only the entries of one atom. */
  if (seams_soap_spectrum_route(sys, n, l, reach, width, path, NULL, 0, NULL, 0, &entries) !=
      SEAMS_OK) {
    dseams_die(sys);
  }
  if (entries > INT_MAX) {
    error("SOAP spectra exceed the R row limit");
  }
  const int atoms = seams_system_count(sys);
  SEXP out = PROTECT(allocMatrix(REALSXP, (int)entries, atoms));
  if (seams_soap_spectrum_route(sys, n, l, reach, width, path, REAL(out),
                                entries * (size_t)atoms, NULL, 0, &entries) != SEAMS_OK) {
    dseams_die(sys);
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_density(SEXP ext, SEXP type, SEXP bins, SEXP axis) {
  seams_system *sys = dseams_sys_of(ext);
  const int type_v = Rf_asInteger(type);
  const int bins_v = Rf_asInteger(bins);
  const int axis_v = Rf_asInteger(axis);
  size_t n_out = 0;
  if (bins_v > 0) {
    const size_t cap = (size_t)bins_v;
    SEXP z = PROTECT(real_n((R_xlen_t)cap));
    SEXP rho = PROTECT(real_n((R_xlen_t)cap));
    if (seams_density_axis(sys, type_v, bins_v, axis_v, REAL(z), REAL(rho), cap, &n_out) !=
        SEAMS_OK) {
      dseams_die(sys);
    }
    if (n_out != cap) {
      rho = PROTECT(Rf_lengthgets(rho, (R_xlen_t)n_out));
      UNPROTECT(3);
      return rho;
    }
    UNPROTECT(2);
    return rho;
  }
  if (seams_density_axis(sys, type_v, bins_v, axis_v, NULL, NULL, 0, &n_out) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP z = PROTECT(real_n((R_xlen_t)n_out));
  SEXP rho = PROTECT(real_n((R_xlen_t)n_out));
  if (seams_density_axis(sys, type_v, bins_v, axis_v, REAL(z), REAL(rho), n_out, &n_out) !=
      SEAMS_OK) {
    dseams_die(sys);
  }
  UNPROTECT(2);
  return rho;
}

SEXP seams_r_fingerprint(SEXP ext, SEXP cutoff, SEXP hops) {
  seams_system *sys = dseams_sys_of(ext);
  seams_topo *fp = NULL;
  if (seams_fingerprint(sys, Rf_asReal(cutoff), 0, 4, SEAMS_GRAPH_CUTOFF, Rf_asInteger(hops), 0,
                        &fp) != SEAMS_OK) {
    dseams_die(sys);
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
  seams_system *sys = dseams_sys_of(ext);
  size_t n_pairs = 0;
  int n_cation = 0, n_anion = 0;
  if (seams_contact_pairs(sys, Rf_translateCharUTF8(STRING_ELT(spec, 0)), &n_pairs, &n_cation,
                          &n_anion) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP out = PROTECT(allocVector(INTSXP, 3));
  INTEGER(out)[0] = (int)n_pairs;
  INTEGER(out)[1] = n_cation;
  INTEGER(out)[2] = n_anion;
  UNPROTECT(1);
  return out;
}

SEXP seams_r_domains(SEXP ext, SEXP cutoff, SEXP spec, SEXP subset) {
  seams_system *sys = dseams_sys_of(ext);
  int n_subset = 0, largest = 0;
  double percolation = 0.0;
  if (seams_domains(sys, Rf_asReal(cutoff), Rf_translateCharUTF8(STRING_ELT(spec, 0)),
                    Rf_asInteger(subset), &n_subset, &largest, &percolation) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP out = PROTECT(real_n(3));
  REAL(out)[0] = n_subset;
  REAL(out)[1] = largest;
  REAL(out)[2] = percolation;
  UNPROTECT(1);
  return out;
}

SEXP seams_r_prisms(SEXP ext, SEXP cutoff) {
  seams_system *sys = dseams_sys_of(ext);
  SEXP perfect = PROTECT(allocVector(INTSXP, 7));
  SEXP imperfect = PROTECT(allocVector(INTSXP, 7));
  if (seams_prisms(sys, Rf_asReal(cutoff), 0, INTEGER(perfect), INTEGER(imperfect), 7) != SEAMS_OK) {
    dseams_die(sys);
  }
  UNPROTECT(2);
  return perfect;
}

SEXP seams_r_monolayer(SEXP ext, SEXP cutoff, SEXP depth, SEXP area) {
  seams_system *sys = dseams_sys_of(ext);
  const int max_depth = Rf_asInteger(depth);
  if (max_depth < 0 || max_depth == INT_MAX) {
    error("depth must be non-negative and less than INT_MAX");
  }
  SEXP counts = PROTECT(allocVector(INTSXP, max_depth + 1));
  if (seams_monolayer(sys, Rf_asReal(cutoff), 0, max_depth, Rf_asReal(area), INTEGER(counts),
                      (size_t)(max_depth + 1)) != SEAMS_OK) {
    dseams_die(sys);
  }
  UNPROTECT(1);
  return counts;
}

SEXP seams_r_vertices(SEXP ext, SEXP cutoff, SEXP depth, SEXP index) {
  seams_system *sys = dseams_sys_of(ext);
  seams_rings *rings = NULL;
  if (seams_rings_find(sys, Rf_asReal(cutoff), 0, SEAMS_GRAPH_CUTOFF, Rf_asInteger(depth), &rings) !=
      SEAMS_OK) {
    dseams_die(sys);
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
  seams_system *sys = dseams_sys_of(ext);
  const int n = seams_system_count(sys);
  SEXP kinds = PROTECT(allocVector(INTSXP, n));
  if (seams_site_table(sys, Rf_translateCharUTF8(STRING_ELT(spec, 0)), INTEGER(kinds), (size_t)n) !=
      SEAMS_OK) {
    dseams_die(sys);
  }
  UNPROTECT(1);
  return kinds;
}

SEXP seams_r_capi_info(void) {
  SEXP out = PROTECT(allocVector(VECSXP, 6));
  SET_VECTOR_ELT(out, 0, ScalarInteger(seams_abi()));
  SET_VECTOR_ELT(out, 1, ScalarInteger(seams_version()));
  SET_VECTOR_ELT(out, 2, ScalarInteger(seams_version_major()));
  SET_VECTOR_ELT(out, 3, ScalarInteger(seams_version_minor()));
  SET_VECTOR_ELT(out, 4, ScalarInteger(seams_version_patch()));
  SET_VECTOR_ELT(out, 5, mkString(seams_version_string()));
  UNPROTECT(1);
  return out;
}

SEXP seams_r_label_name(SEXP label) {
  return mkString(seams_label_name(Rf_asInteger(label)));
}

SEXP seams_r_ring_symmetry_name(SEXP sym) {
  return mkString(seams_ring_symmetry_name(Rf_asInteger(sym)));
}

SEXP seams_r_set_atoms(SEXP ext, SEXP xyz, SEXP box, SEXP types, SEXP ids) {
  seams_system *sys = dseams_sys_of(ext);
  SEXP dim = getAttrib(xyz, R_DimSymbol);
  if (TYPEOF(dim) != INTSXP || LENGTH(dim) != 2 || INTEGER(dim)[1] != 3) {
    error("xyz must be an n x 3 numeric matrix");
  }
  /* The dimension is an R integer. Index in R_xlen_t so i + n and
     2 * n are not signed int sums. */
  const R_xlen_t n = INTEGER(dim)[0];
  if (TYPEOF(xyz) != REALSXP) {
    error("xyz must be numeric");
  }
  /* dim can claim more rows than the vector holds. Read nothing until
     the length matches n x 3. */
  if (n < 0 || n > R_XLEN_T_MAX / 3 || XLENGTH(xyz) != n * 3) {
    error("xyz must be an n x 3 numeric matrix");
  }
  if (TYPEOF(box) != REALSXP) {
    error("box must be numeric");
  }
  const int *types_ptr = NULL;
  if (!isNull(types)) {
    if (TYPEOF(types) != INTSXP || XLENGTH(types) != n) {
      error("types must be an integer vector of length n");
    }
    types_ptr = INTEGER(types);
  }
  const int *ids_ptr = NULL;
  if (!isNull(ids)) {
    if (TYPEOF(ids) != INTSXP || XLENGTH(ids) != n) {
      error("ids must be an integer vector of length n");
    }
    ids_ptr = INTEGER(ids);
  }
  const size_t n_atoms = (size_t)(n > 0 ? n : 0);
  double *packed = (double *)calloc(n_atoms > 0 ? n_atoms * 3 : 1, sizeof(double));
  if (packed == NULL) {
    error("out of memory");
  }
  const double *src = REAL(xyz);
  for (R_xlen_t i = 0; i < n; ++i) {
    packed[3 * (size_t)i + 0] = src[i];
    packed[3 * (size_t)i + 1] = src[i + n];
    packed[3 * (size_t)i + 2] = src[i + 2 * n];
  }
  const int code = seams_system_set_atoms(sys, packed, n_atoms, REAL(box),
                                          (size_t)XLENGTH(box), types_ptr, ids_ptr);
  free(packed);
  if (code != SEAMS_OK) {
    dseams_die(sys);
  }
  return ScalarInteger((int)n);
}

SEXP seams_r_box(SEXP ext) {
  seams_system *sys = dseams_sys_of(ext);
  SEXP out = PROTECT(real_n(9));
  if (seams_system_box(sys, REAL(out), 9) != SEAMS_OK) {
    dseams_die(sys);
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_positions(SEXP ext) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n = 0;
  if (seams_system_natoms(sys, &n) != SEAMS_OK) {
    dseams_die(sys);
  }
  if (n > (size_t)INT_MAX) {
    error("atom count does not fit an R matrix");
  }
  /* R_alloc storage is released if allocMatrix longjmps. */
  double *buf = (double *)R_alloc(n > 0 ? n * 3 : 1, (int)sizeof(double));
  if (n > 0 && seams_system_positions(sys, buf, n * 3) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP mat = PROTECT(allocMatrix(REALSXP, (int)n, 3));
  double *dst = REAL(mat);
  for (size_t i = 0; i < n; ++i) {
    dst[i] = buf[3 * i + 0];
    dst[i + n] = buf[3 * i + 1];
    dst[i + 2 * n] = buf[3 * i + 2];
  }
  UNPROTECT(1);
  return mat;
}

SEXP seams_r_types(SEXP ext) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n = 0;
  if (seams_system_natoms(sys, &n) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP out = PROTECT(allocVector(INTSXP, (R_xlen_t)n));
  if (n > 0 && seams_system_types(sys, INTEGER(out), n) != SEAMS_OK) {
    dseams_die(sys);
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_ids(SEXP ext) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n = 0;
  if (seams_system_natoms(sys, &n) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP out = PROTECT(allocVector(INTSXP, (R_xlen_t)n));
  if (n > 0 && seams_system_ids(sys, INTEGER(out), n) != SEAMS_OK) {
    dseams_die(sys);
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_system_symmetry(SEXP ext, SEXP shell_rmsd) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n = 0;
  if (seams_system_natoms(sys, &n) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP out = PROTECT(allocVector(INTSXP, (R_xlen_t)n));
  if (seams_system_symmetry(sys, Rf_asReal(shell_rmsd), INTEGER(out), n) != SEAMS_OK) {
    dseams_die(sys);
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_q4q6(SEXP ext, SEXP cutoff, SEXP type) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n = 0;
  if (seams_system_natoms(sys, &n) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP q4 = PROTECT(real_n((R_xlen_t)n));
  SEXP q6 = PROTECT(real_n((R_xlen_t)n));
  if (seams_q4q6_n(sys, Rf_asReal(cutoff), Rf_asInteger(type),
                   REAL(q4), n, REAL(q6), n) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP out = PROTECT(allocVector(VECSXP, 2));
  SET_VECTOR_ELT(out, 0, q4);
  SET_VECTOR_ELT(out, 1, q6);
  UNPROTECT(3);
  return out;
}

SEXP seams_r_q6bar(SEXP ext, SEXP cutoff, SEXP type, SEXP ice_cut) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n = 0;
  if (seams_system_natoms(sys, &n) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP q6bar = PROTECT(real_n((R_xlen_t)n));
  double mean = 0.0, median = 0.0;
  int n_ice = 0;
  if (seams_q6bar(sys, Rf_asReal(cutoff), Rf_asInteger(type), Rf_asReal(ice_cut),
                  REAL(q6bar), n, &mean, &median, &n_ice) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP out = PROTECT(allocVector(VECSXP, 4));
  SET_VECTOR_ELT(out, 0, q6bar);
  SET_VECTOR_ELT(out, 1, ScalarReal(mean));
  SET_VECTOR_ELT(out, 2, ScalarReal(median));
  SET_VECTOR_ELT(out, 3, ScalarInteger(n_ice));
  UNPROTECT(2);
  return out;
}

SEXP seams_r_ql(SEXP ext, SEXP cutoff, SEXP type, SEXP order, SEXP graph) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n = 0;
  if (seams_system_natoms(sys, &n) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP ql = PROTECT(real_n((R_xlen_t)n));
  SEXP qlbar = PROTECT(real_n((R_xlen_t)n));
  if (seams_ql(sys, Rf_asReal(cutoff), Rf_asInteger(type), Rf_asInteger(order),
               Rf_asInteger(graph), REAL(ql), n, REAL(qlbar), n) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP out = PROTECT(allocVector(VECSXP, 2));
  SET_VECTOR_ELT(out, 0, ql);
  SET_VECTOR_ELT(out, 1, qlbar);
  UNPROTECT(3);
  return out;
}

typedef struct {
  native_slot slot;
  size_t n;
  int n_hex;
  int n_cubic;
  int n_water;
  int n_both;
} cages_work;

static SEXP cages_alloc(void *data) {
  cages_work *w = (cages_work *)data;
  seams_cage_set *cages = (seams_cage_set *)w->slot.handle;
  SEXP labels = keep(&w->slot, allocVector(INTSXP, (R_xlen_t)w->n));
  int code = seams_cages_labels(cages, INTEGER(labels), w->n);
  if (code == SEAMS_OK) {
    code = seams_cages_counts(cages, &w->n_hex, &w->n_cubic, &w->n_water, &w->n_both);
  }
  remember_error(&w->slot, cages, code);
  if (code != SEAMS_OK) {
    return end_alloc(&w->slot, R_NilValue);
  }
  SEXP counts = keep(&w->slot, allocVector(INTSXP, 4));
  INTEGER(counts)[0] = w->n_hex;
  INTEGER(counts)[1] = w->n_cubic;
  INTEGER(counts)[2] = w->n_water;
  INTEGER(counts)[3] = w->n_both;
  SEXP out = keep(&w->slot, allocVector(VECSXP, 2));
  SET_VECTOR_ELT(out, 0, labels);
  SET_VECTOR_ELT(out, 1, counts);
  return end_alloc(&w->slot, out);
}

SEXP seams_r_cages_labels(SEXP ext, SEXP cutoff, SEXP type, SEXP graph, SEXP k, SEXP complete) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n = 0;
  if (seams_system_natoms(sys, &n) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP cont = PROTECT(R_MakeUnwindCont());
  seams_cage_set *cages = NULL;
  if (seams_cages(sys, Rf_asReal(cutoff), Rf_asInteger(type), Rf_asInteger(graph),
                  Rf_asInteger(k), Rf_asInteger(complete), &cages) != SEAMS_OK) {
    UNPROTECT(1);
    dseams_die(sys);
  }
  cages_work work = {0};
  work.slot.kind = NATIVE_CAGES;
  work.slot.handle = cages;
  work.n = n;
  return call_guard(cages_alloc, &work, cont);
}

SEXP seams_r_signature_edge(SEXP ext, SEXP cutoff, SEXP type, SEXP graph, SEXP spec, SEXP edge) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n_cages = 0, n_atoms = 0;
  if (seams_signature_cages_edge(sys, Rf_asReal(cutoff), Rf_asInteger(type), Rf_asInteger(graph),
                                 Rf_translateCharUTF8(STRING_ELT(spec, 0)),
                                 Rf_translateCharUTF8(STRING_ELT(edge, 0)),
                                 &n_cages, &n_atoms) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP out = PROTECT(allocVector(INTSXP, 2));
  INTEGER(out)[0] = (int)n_cages;
  INTEGER(out)[1] = (int)n_atoms;
  UNPROTECT(1);
  return out;
}

typedef struct {
  native_slot slot;
  size_t nrows;
  size_t n_off;
  size_t nnz;
} neighbours_work;

static SEXP neighbours_alloc(void *data) {
  neighbours_work *w = (neighbours_work *)data;
  seams_neighbours *nb = (seams_neighbours *)w->slot.handle;
  int code = seams_neighbours_nrows(nb, &w->nrows);
  if (code == SEAMS_OK) {
    code = seams_neighbours_copy(nb, NULL, 0, &w->n_off, NULL, 0, &w->nnz);
  }
  SEXP offsets = keep(&w->slot, allocVector(INTSXP, (R_xlen_t)w->n_off));
  SEXP cols = keep(&w->slot, allocVector(INTSXP, (R_xlen_t)w->nnz));
  int dummy = 0;
  if (code == SEAMS_OK) {
    code = seams_neighbours_copy(
        nb, w->n_off > 0 ? INTEGER(offsets) : &dummy, w->n_off, &w->n_off,
        w->nnz > 0 ? INTEGER(cols) : &dummy, w->nnz, &w->nnz);
  }
  remember_error(&w->slot, nb, code);
  if (code != SEAMS_OK) {
    return end_alloc(&w->slot, R_NilValue);
  }
  SEXP out = keep(&w->slot, allocVector(VECSXP, 3));
  SET_VECTOR_ELT(out, 0, offsets);
  SET_VECTOR_ELT(out, 1, cols);
  SET_VECTOR_ELT(out, 2, ScalarInteger((int)w->nrows));
  return end_alloc(&w->slot, out);
}

SEXP seams_r_neighbours(SEXP ext, SEXP cutoff, SEXP type, SEXP graph) {
  seams_system *sys = dseams_sys_of(ext);
  SEXP cont = PROTECT(R_MakeUnwindCont());
  seams_neighbours *nb = NULL;
  if (seams_neighbours_build(sys, Rf_asReal(cutoff), Rf_asInteger(type),
                             Rf_asInteger(graph), &nb) != SEAMS_OK) {
    UNPROTECT(1);
    dseams_die(sys);
  }
  neighbours_work work = {0};
  work.slot.kind = NATIVE_NEIGHBOURS;
  work.slot.handle = nb;
  return call_guard(neighbours_alloc, &work, cont);
}

typedef struct {
  native_slot slot;
  int depth;
  size_t n_rings;
  double frac;
} rings_work;

static SEXP rings_alloc(void *data) {
  rings_work *w = (rings_work *)data;
  seams_rings *rings = (seams_rings *)w->slot.handle;
  int code = seams_rings_nrings(rings, &w->n_rings);
  if (code == SEAMS_OK) {
    code = seams_rings_fraction(rings, 0, &w->frac);
  }
  if (w->depth < 0 || w->depth == INT_MAX) {
    error("max_depth must be non-negative and less than INT_MAX");
  }
  SEXP hist = keep(&w->slot, allocVector(INTSXP, w->depth + 1));
  if (code == SEAMS_OK) {
    code = seams_rings_histogram_n(rings, INTEGER(hist), (size_t)(w->depth + 1));
  }
  SEXP sizes = keep(&w->slot, allocVector(INTSXP, (R_xlen_t)w->n_rings));
  SEXP sym = keep(&w->slot, allocVector(INTSXP, (R_xlen_t)w->n_rings));
  if (code == SEAMS_OK && w->n_rings > 0) {
    code = seams_rings_labels_n(rings, INTEGER(sizes), w->n_rings, INTEGER(sym), w->n_rings);
  }
  remember_error(&w->slot, rings, code);
  if (code != SEAMS_OK) {
    return end_alloc(&w->slot, R_NilValue);
  }
  SEXP out = keep(&w->slot, allocVector(VECSXP, 5));
  SET_VECTOR_ELT(out, 0, ScalarInteger((int)w->n_rings));
  SET_VECTOR_ELT(out, 1, hist);
  SET_VECTOR_ELT(out, 2, sizes);
  SET_VECTOR_ELT(out, 3, sym);
  SET_VECTOR_ELT(out, 4, ScalarReal(w->frac));
  return end_alloc(&w->slot, out);
}

SEXP seams_r_rings(SEXP ext, SEXP cutoff, SEXP type, SEXP graph, SEXP max_depth) {
  seams_system *sys = dseams_sys_of(ext);
  const int depth = Rf_asInteger(max_depth);
  if (depth < 0 || depth == INT_MAX) {
    error("max_depth must be non-negative and less than INT_MAX");
  }
  SEXP cont = PROTECT(R_MakeUnwindCont());
  seams_rings *rings = NULL;
  if (seams_rings_find(sys, Rf_asReal(cutoff), Rf_asInteger(type),
                       Rf_asInteger(graph), depth, &rings) != SEAMS_OK) {
    UNPROTECT(1);
    dseams_die(sys);
  }
  rings_work work = {0};
  work.slot.kind = NATIVE_RINGS;
  work.slot.handle = rings;
  work.depth = depth;
  return call_guard(rings_alloc, &work, cont);
}

typedef struct {
  native_slot slot;
  int rsize;
  size_t nrows;
  size_t n_rings;
} chordless_work;

static SEXP chordless_alloc(void *data) {
  chordless_work *w = (chordless_work *)data;
  seams_neighbours *nb = (seams_neighbours *)w->slot.handle;
  int dummy = 0;
  int code = seams_neighbours_nrows(nb, &w->nrows);
  SEXP per_atom = keep(&w->slot, allocVector(INTSXP, (R_xlen_t)w->nrows));
  if (code == SEAMS_OK) {
    code = seams_rings_chordless(nb, w->rsize, NULL, 0, &w->n_rings,
                                 w->nrows > 0 ? INTEGER(per_atom) : &dummy, w->nrows);
  }
  if (w->n_rings > (size_t)INT_MAX) {
    error("ring count does not fit an R matrix");
  }
  SEXP mat = keep(&w->slot, allocMatrix(INTSXP, (int)w->n_rings, w->rsize > 0 ? w->rsize : 1));
  if (code == SEAMS_OK && w->n_rings > 0) {
    /* R_alloc dies with the .Call if a later allocator longjmps.
       A non-positive width still calls the engine with a non-NULL
       buffer of length zero, matching the old calloc(0) path. */
    size_t width = w->rsize > 0 ? (size_t)w->rsize : 0;
    size_t nbuf = w->n_rings * width;
    int *buf = (int *)R_alloc(nbuf > 0 ? nbuf : 1, (int)sizeof(int));
    code = seams_rings_chordless(nb, w->rsize, buf, nbuf, &w->n_rings, NULL, 0);
    if (code == SEAMS_OK && w->rsize > 0) {
      int *dst = INTEGER(mat);
      for (size_t r = 0; r < w->n_rings; ++r) {
        for (int c = 0; c < w->rsize; ++c) {
          dst[r + (size_t)c * w->n_rings] = buf[r * (size_t)w->rsize + (size_t)c];
        }
      }
    }
  }
  remember_error(&w->slot, nb, code);
  if (code != SEAMS_OK) {
    return end_alloc(&w->slot, R_NilValue);
  }
  SEXP out = keep(&w->slot, allocVector(VECSXP, 3));
  SET_VECTOR_ELT(out, 0, ScalarInteger((int)w->n_rings));
  SET_VECTOR_ELT(out, 1, mat);
  SET_VECTOR_ELT(out, 2, per_atom);
  return end_alloc(&w->slot, out);
}

SEXP seams_r_rings_chordless(SEXP ext, SEXP cutoff, SEXP type, SEXP graph, SEXP size) {
  seams_system *sys = dseams_sys_of(ext);
  const int rsize = Rf_asInteger(size);
  SEXP cont = PROTECT(R_MakeUnwindCont());
  seams_neighbours *nb = NULL;
  if (seams_neighbours_build(sys, Rf_asReal(cutoff), Rf_asInteger(type),
                             Rf_asInteger(graph), &nb) != SEAMS_OK) {
    UNPROTECT(1);
    dseams_die(sys);
  }
  chordless_work work = {0};
  work.slot.kind = NATIVE_NEIGHBOURS;
  work.slot.handle = nb;
  work.rsize = rsize;
  return call_guard(chordless_alloc, &work, cont);
}

typedef struct {
  native_slot slot;
  size_t n;
} fingerprint_work;

static char *scratch_z(size_t n) {
  if (n == 0 || n > (size_t)LONG_MAX) {
    error("out of memory");
  }
  return S_alloc((long)n, 1);
}

static SEXP fingerprint_alloc(void *data) {
  fingerprint_work *w = (fingerprint_work *)data;
  seams_topo *fp = (seams_topo *)w->slot.handle;
  size_t key_len = 0;
  int code = seams_fingerprint_key(fp, NULL, 0, &key_len);
  /* S_alloc is reclaimed if mkString, allocVector, or mkChar longjmps. */
  char *key_buf = scratch_z(key_len + 1);
  if (code == SEAMS_OK) {
    code = seams_fingerprint_key(fp, key_buf, key_len + 1, &key_len);
  }
  SEXP key_sexp = keep(&w->slot, mkString(code == SEAMS_OK ? key_buf : ""));
  SEXP atom_keys = keep(&w->slot, allocVector(STRSXP, (R_xlen_t)w->n));
  for (size_t i = 0; i < w->n && code == SEAMS_OK; ++i) {
    size_t alen = 0;
    code = seams_fingerprint_atom(fp, (int)i, NULL, 0, &alen);
    if (code == SEAMS_OK) {
      char *abuf = scratch_z(alen + 1);
      code = seams_fingerprint_atom(fp, (int)i, abuf, alen + 1, &alen);
      if (code == SEAMS_OK) {
        SET_STRING_ELT(atom_keys, (R_xlen_t)i, mkChar(abuf));
      }
    }
  }
  SEXP rings = keep(&w->slot, allocVector(INTSXP, 13));
  if (code == SEAMS_OK) {
    code = seams_fingerprint_rings(fp, INTEGER(rings), 13);
  }
  remember_error(&w->slot, fp, code);
  if (code != SEAMS_OK) {
    return end_alloc(&w->slot, R_NilValue);
  }
  SEXP out = keep(&w->slot, allocVector(VECSXP, 3));
  SET_VECTOR_ELT(out, 0, key_sexp);
  SET_VECTOR_ELT(out, 1, atom_keys);
  SET_VECTOR_ELT(out, 2, rings);
  return end_alloc(&w->slot, out);
}

SEXP seams_r_fingerprint_atoms(SEXP ext, SEXP cutoff, SEXP type, SEXP k,
                               SEXP graph, SEXP hops, SEXP color_types) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n = 0;
  if (seams_system_natoms(sys, &n) != SEAMS_OK) {
    dseams_die(sys);
  }
  SEXP cont = PROTECT(R_MakeUnwindCont());
  seams_topo *fp = NULL;
  if (seams_fingerprint(sys, Rf_asReal(cutoff), Rf_asInteger(type), Rf_asInteger(k),
                        Rf_asInteger(graph), Rf_asInteger(hops),
                        Rf_asInteger(color_types), &fp) != SEAMS_OK) {
    UNPROTECT(1);
    dseams_die(sys);
  }
  fingerprint_work work = {0};
  work.slot.kind = NATIVE_FINGERPRINT;
  work.slot.handle = fp;
  work.n = n;
  return call_guard(fingerprint_alloc, &work, cont);
}

typedef struct {
  native_slot slot;
  size_t prof_n;
  double z_enter;
  double z_exit;
  double thickness;
  int found;
  double c_ice;
  double c_liquid;
  double k_rej;
  int defined;
  int n_pockets;
  int reservoir;
} brine_work;

static SEXP brine_alloc(void *data) {
  brine_work *w = (brine_work *)data;
  seams_brine *front = (seams_brine *)w->slot.handle;
  int code = seams_brine_fronts(front, &w->z_enter, &w->z_exit, &w->thickness, &w->found);
  if (code == SEAMS_OK) {
    code = seams_brine_rejection(front, &w->c_ice, &w->c_liquid, &w->k_rej, &w->defined);
  }
  if (code == SEAMS_OK) {
    code = seams_brine_pockets(front, &w->n_pockets, &w->reservoir);
  }
  if (code == SEAMS_OK) {
    code = seams_brine_profile(front, NULL, NULL, NULL, 0, &w->prof_n);
  }
  SEXP z_mid = keep(&w->slot, real_n((R_xlen_t)w->prof_n));
  SEXP molality = keep(&w->slot, real_n((R_xlen_t)w->prof_n));
  SEXP ice_frac = keep(&w->slot, real_n((R_xlen_t)w->prof_n));
  if (code == SEAMS_OK && w->prof_n > 0) {
    code = seams_brine_profile(front, REAL(z_mid), REAL(molality), REAL(ice_frac), w->prof_n,
                               &w->prof_n);
  }
  remember_error(&w->slot, front, code);
  if (code != SEAMS_OK) {
    return end_alloc(&w->slot, R_NilValue);
  }
  SEXP fronts = keep(&w->slot, real_n(4));
  REAL(fronts)[0] = w->z_enter;
  REAL(fronts)[1] = w->z_exit;
  REAL(fronts)[2] = w->thickness;
  REAL(fronts)[3] = (double)w->found;
  SEXP rej = keep(&w->slot, real_n(4));
  REAL(rej)[0] = w->c_ice;
  REAL(rej)[1] = w->c_liquid;
  REAL(rej)[2] = w->k_rej;
  REAL(rej)[3] = (double)w->defined;
  SEXP pockets = keep(&w->slot, allocVector(INTSXP, 2));
  INTEGER(pockets)[0] = w->n_pockets;
  INTEGER(pockets)[1] = w->reservoir;
  SEXP out = keep(&w->slot, allocVector(VECSXP, 6));
  SET_VECTOR_ELT(out, 0, fronts);
  SET_VECTOR_ELT(out, 1, rej);
  SET_VECTOR_ELT(out, 2, z_mid);
  SET_VECTOR_ELT(out, 3, molality);
  SET_VECTOR_ELT(out, 4, ice_frac);
  SET_VECTOR_ELT(out, 5, pockets);
  return end_alloc(&w->slot, out);
}

SEXP seams_r_brine(SEXP ext, SEXP ice, SEXP water_type, SEXP ion_type,
                   SEXP n_bins, SEXP axis) {
  seams_system *sys = dseams_sys_of(ext);
  if (TYPEOF(ice) != INTSXP) {
    error("ice must be an integer vector");
  }
  SEXP cont = PROTECT(R_MakeUnwindCont());
  seams_brine *front = NULL;
  if (seams_brine_analyse(sys, INTEGER(ice), (size_t)XLENGTH(ice),
                          Rf_asInteger(water_type), Rf_asInteger(ion_type),
                          Rf_asInteger(n_bins), Rf_asInteger(axis), &front) != SEAMS_OK) {
    UNPROTECT(1);
    dseams_die(sys);
  }
  brine_work work = {0};
  work.slot.kind = NATIVE_BRINE;
  work.slot.handle = front;
  return call_guard(brine_alloc, &work, cont);
}

/* R_init_dseams publishes these addresses. dseams_capi is linked
   against the same symbols and is the library R calls. The bodies,
   including finalizers, stay in this library, which the loader keeps
   mapped while dseams_capi is open. */
void seams_register_ccallables(DllInfo *dll) {
  (void)dll;
#define SEAMS_R_ROW(name, n) R_RegisterCCallable("dseams", #name, (DL_FUNC)name);
  SEAMS_R_CALLS(SEAMS_R_ROW)
#undef SEAMS_R_ROW
}
