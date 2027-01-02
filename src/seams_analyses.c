/* Copyright (c) d-SEAMS developers */
/* .Call shims for molecules, paths, pores, local order and collective
   variables. R has one row for each atom and counts atoms from one. The
   library has three numbers for each atom and counts from zero. Scratch
   comes from R_alloc, which an R error frees. */

#include <limits.h>
#include <stdint.h>
#include <string.h>

#include <R.h>
#include <Rinternals.h>

#include "seams.h"
#include "seams_capi_table.h"
#include "seams_r.h"

/* ---- Arguments ---------------------------------------------------- */

static size_t rows_of(SEXP m, int columns, const char *what) {
  SEXP dim = getAttrib(m, R_DimSymbol);
  if (TYPEOF(m) != REALSXP || TYPEOF(dim) != INTSXP || LENGTH(dim) != 2 ||
      INTEGER(dim)[1] != columns ||
      XLENGTH(m) != (R_xlen_t)INTEGER(dim)[0] * columns) {
    error("%s must be a numeric matrix with %d columns", what, columns);
  }
  return (size_t)INTEGER(dim)[0];
}

/* n rows of three columns as n triples. */
static void pack(const double *columns, size_t n, double *triples) {
  for (size_t i = 0; i < n; ++i) {
    for (size_t k = 0; k < 3; ++k) {
      triples[3 * i + k] = columns[i + k * n];
    }
  }
}

static void unpack(const double *triples, size_t n, double *columns) {
  for (size_t i = 0; i < n; ++i) {
    for (size_t k = 0; k < 3; ++k) {
      columns[i + k * n] = triples[3 * i + k];
    }
  }
}

static double *scratch(size_t n) { return (double *)R_alloc(n > 0 ? n : 1, sizeof(double)); }

static const double *triples_of(SEXP m, size_t *n, const char *what) {
  *n = rows_of(m, 3, what);
  double *out = scratch(3 * *n);
  pack(REAL(m), *n, out);
  return out;
}

static SEXP matrix_of(const double *triples, size_t n) {
  SEXP out = PROTECT(allocMatrix(REALSXP, (int)n, 3));
  unpack(triples, n, REAL(out));
  UNPROTECT(1);
  return out;
}

/* NULL for R's NULL, else the numbers of a vector with n of them. */
static const double *reals_or_null(SEXP v, size_t n, const char *what) {
  if (isNull(v)) {
    return NULL;
  }
  if (TYPEOF(v) != REALSXP || (size_t)XLENGTH(v) != n) {
    error("%s must have %lu numbers", what, (unsigned long)n);
  }
  return REAL(v);
}

static const int *ints_or_null(SEXP v, size_t n, const char *what) {
  if (isNull(v)) {
    return NULL;
  }
  if (TYPEOF(v) != INTSXP || (size_t)XLENGTH(v) != n) {
    error("%s must have %lu integers", what, (unsigned long)n);
  }
  return INTEGER(v);
}

static size_t length_or_zero(SEXP v) { return isNull(v) ? 0 : (size_t)XLENGTH(v); }

/* Places from zero of atoms that R counts from one. NULL stands for every
   atom, and so does an empty selection in C, so an empty one is refused. */
static const int *places_of(SEXP atoms, int natoms, size_t *n, const char *what) {
  *n = length_or_zero(atoms);
  if (isNull(atoms)) {
    return NULL;
  }
  if (TYPEOF(atoms) != INTSXP || *n == 0) {
    error("%s must name at least one atom", what);
  }
  int *out = (int *)R_alloc(*n, sizeof(int));
  for (size_t i = 0; i < *n; ++i) {
    const int atom = INTEGER(atoms)[i];
    if (atom == NA_INTEGER || atom < 1 || atom > natoms) {
      error("%s must lie between 1 and %d", what, natoms);
    }
    out[i] = atom - 1;
  }
  return out;
}

static size_t count_of(size_t n, const char *what) {
  if (n > INT_MAX) {
    error("%s: too many rows for an R matrix", what);
  }
  return n;
}

static SEXP column(SEXP list, int place, SEXPTYPE type, size_t n) {
  SEXP out = allocVector(type, (R_xlen_t)n);
  SET_VECTOR_ELT(list, place, out);
  return out;
}

static double *real_column(SEXP list, int place, size_t n) {
  return REAL(column(list, place, REALSXP, n));
}

static int *int_column(SEXP list, int place, size_t n) {
  return INTEGER(column(list, place, INTSXP, n));
}

static void sizes_to_column(SEXP list, int place, const size_t *sizes, size_t n) {
  double *out = real_column(list, place, n);
  for (size_t i = 0; i < n; ++i) {
    out[i] = (double)sizes[i];
  }
}

static void ok(seams_status status, const void *handle) {
  if (status != SEAMS_OK) {
    dseams_die(handle);
  }
}

/* ---- The frame ---------------------------------------------------- */

SEXP seams_r_mols(SEXP ext) {
  const seams_system *sys = dseams_sys_of(ext);
  const size_t n = (size_t)seams_system_count(sys);
  SEXP out = PROTECT(allocVector(INTSXP, (R_xlen_t)n));
  ok(seams_mols(sys, INTEGER(out), n), sys);
  UNPROTECT(1);
  return out;
}

SEXP seams_r_set_mols(SEXP ext, SEXP mols) {
  seams_system *sys = dseams_sys_of(ext);
  ok(seams_set_mols(sys, INTEGER(mols), (size_t)XLENGTH(mols)), sys);
  return ext;
}

SEXP seams_r_set_positions(SEXP ext, SEXP xyz, SEXP box) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n = 0;
  const double *places = triples_of(xyz, &n, "positions");
  const double *cell = reals_or_null(box, 9, "cell");
  ok(seams_system_set_positions(sys, places, n, cell, cell == NULL ? 0 : 9), sys);
  return ext;
}

SEXP seams_r_stage_positions(SEXP ext, SEXP enable) {
  seams_system *sys = dseams_sys_of(ext);
  ok(seams_system_stage_positions(sys, Rf_asLogical(enable) == TRUE), sys);
  return ext;
}

/* ---- Local order, bonds and rings --------------------------------- */

/* The local structure index when `index` is true, else the tetrahedral
   order: of the four nearest partners without a cutoff, and of every
   partner up to it with one. */
SEXP seams_r_local_order(SEXP ext, SEXP centres, SEXP partners, SEXP cutoff, SEXP index) {
  seams_system *sys = dseams_sys_of(ext);
  const int natoms = seams_system_count(sys);
  size_t n_centres = 0, n_partners = 0;
  const int *from = places_of(centres, natoms, &n_centres, "centres");
  const int *to = places_of(partners, natoms, &n_partners, "partners");
  const size_t n = from == NULL ? (size_t)natoms : n_centres;
  SEXP out = PROTECT(allocVector(REALSXP, (R_xlen_t)n));
  if (Rf_asLogical(index) == TRUE) {
    ok(seams_lsi(sys, from, n_centres, to, n_partners, Rf_asReal(cutoff), REAL(out), n), sys);
  } else {
    const int nearest = isNull(cutoff);
    ok(seams_tetrahedral_order(
           sys, from, n_centres, to, n_partners,
           nearest ? SEAMS_TETRAHEDRAL_NEAREST_FOUR : SEAMS_TETRAHEDRAL_WITHIN_CUTOFF,
           nearest ? 0.0 : Rf_asReal(cutoff), REAL(out), n),
       sys);
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_hbond_edges(SEXP ext, SEXP cutoff, SEXP oxygen, SEXP hydrogen, SEXP dist,
                         SEXP angle) {
  seams_system *sys = dseams_sys_of(ext);
  const int fields = SEAMS_HBOND_EDGE_WITH_H | SEAMS_HBOND_EDGE_WITH_GEOMETRY;
  size_t n = 0;
  ok(seams_hbond_edges(sys, Rf_asReal(cutoff), Rf_asInteger(oxygen), Rf_asInteger(hydrogen),
                       Rf_asReal(dist), Rf_asReal(angle), fields, NULL, 0, &n),
     sys);
  count_of(n, "hydrogen bonds");
  seams_hbond_edge *edges = (seams_hbond_edge *)R_alloc(n > 0 ? n : 1, sizeof(seams_hbond_edge));
  for (size_t i = 0; i < n; ++i) {
    edges[i].size = sizeof(seams_hbond_edge);
  }
  if (n > 0) {
    ok(seams_hbond_edges(sys, Rf_asReal(cutoff), Rf_asInteger(oxygen), Rf_asInteger(hydrogen),
                         Rf_asReal(dist), Rf_asReal(angle), fields, edges, n, &n),
       sys);
  }
  SEXP out = PROTECT(allocVector(VECSXP, 5));
  int *donor = int_column(out, 0, n);
  int *acceptor = int_column(out, 1, n);
  int *proton = int_column(out, 2, n);
  double *length = real_column(out, 3, n);
  double *bend = real_column(out, 4, n);
  for (size_t i = 0; i < n; ++i) {
    donor[i] = (int)edges[i].donor + 1;
    acceptor[i] = (int)edges[i].acceptor + 1;
    proton[i] = (int)edges[i].hydrogen + 1;
    length[i] = edges[i].d_DA;
    bend[i] = edges[i].angle;
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_coverage(SEXP ext, SEXP cutoff, SEXP type, SEXP depth) {
  seams_system *sys = dseams_sys_of(ext);
  SEXP out = PROTECT(allocVector(REALSXP, 3));
  double *area = REAL(out);
  ok(seams_coverage(sys, Rf_asReal(cutoff), Rf_asInteger(type), Rf_asInteger(depth), area,
                    area + 1, area + 2),
     sys);
  UNPROTECT(1);
  return out;
}

static void rings_fin(SEXP ext) {
  seams_rings *rings = (seams_rings *)R_ExternalPtrAddr(ext);
  if (rings != NULL) {
    seams_rings_destroy(rings);
  }
  R_ClearExternalPtr(ext);
}

SEXP seams_r_rings_winding(SEXP ext, SEXP cutoff, SEXP type, SEXP graph, SEXP depth, SEXP axis) {
  seams_system *sys = dseams_sys_of(ext);
  SEXP held = PROTECT(R_MakeExternalPtr(NULL, R_NilValue, R_NilValue));
  R_RegisterCFinalizerEx(held, rings_fin, TRUE);
  seams_rings *rings = NULL;
  const seams_status found = seams_rings_find(sys, Rf_asReal(cutoff), Rf_asInteger(type),
                                              Rf_asInteger(graph), Rf_asInteger(depth), &rings);
  R_SetExternalPtrAddr(held, rings);
  ok(found, sys);
  size_t n = 0;
  ok(seams_rings_nrings(rings, &n), rings);
  count_of(n, "rings");
  SEXP out = PROTECT(allocVector(VECSXP, 3));
  int *size = int_column(out, 0, n);
  int *winding = int_column(out, 1, n);
  int *closed = LOGICAL(column(out, 2, LGLSXP, n));
  if (n > 0) {
    int *symmetry = (int *)R_alloc(n, sizeof(int));
    ok(seams_rings_labels_n(rings, size, n, symmetry, n), rings);
    ok(seams_rings_winding(rings, Rf_asInteger(axis), winding, n, closed, n), rings);
  }
  rings_fin(held);
  UNPROTECT(2);
  return out;
}

/* ---- Densities, pores and guests ---------------------------------- */

SEXP seams_r_density_line(SEXP ext, SEXP type, SEXP bins, SEXP axis, SEXP direction, SEXP origin,
                          SEXP masses) {
  seams_system *sys = dseams_sys_of(ext);
  const size_t natoms = (size_t)seams_system_count(sys);
  const double *line = reals_or_null(direction, 3, "along");
  const double *mass = reals_or_null(masses, natoms, "masses");
  const int n_bins = Rf_asInteger(bins);
  if (n_bins == NA_INTEGER || n_bins < 1) {
    error("bins must be at least one");
  }
  const size_t cap = (size_t)n_bins;
  size_t n = 0;
  SEXP out = PROTECT(allocVector(VECSXP, 4));
  double *coordinate = real_column(out, 0, cap);
  double *number = real_column(out, 1, cap);
  double *density = real_column(out, 2, cap);
  double *volume = real_column(out, 3, cap);
  ok(seams_density_fractional(sys, Rf_asInteger(type), n_bins, Rf_asInteger(axis), line,
                              line == NULL ? 0 : 3, Rf_asReal(origin), mass, length_or_zero(masses),
                              coordinate, number, density, volume, cap, &n),
     sys);
  UNPROTECT(1);
  return out;
}

SEXP seams_r_pore_frame(SEXP ext, SEXP type, SEXP axis, SEXP direction, SEXP centre) {
  seams_system *sys = dseams_sys_of(ext);
  const double *line = reals_or_null(direction, 3, "along");
  const double *middle = reals_or_null(centre, 3, "centre");
  SEXP out = PROTECT(allocVector(VECSXP, 4));
  double *unit = real_column(out, 0, 3);
  double *place = real_column(out, 1, 3);
  double *fraction = real_column(out, 2, 3);
  int *edge = int_column(out, 3, 1);
  ok(seams_pore_frame(sys, Rf_asInteger(type), Rf_asInteger(axis), line, line == NULL ? 0 : 3,
                      middle, middle == NULL ? 0 : 3, unit, place, fraction, edge),
     sys);
  UNPROTECT(1);
  return out;
}

SEXP seams_r_pore_profiles(SEXP ext, SEXP type, SEXP bins, SEXP r_max, SEXP axis, SEXP direction,
                           SEXP centre, SEXP framework, SEXP origin, SEXP masses) {
  seams_system *sys = dseams_sys_of(ext);
  const size_t natoms = (size_t)seams_system_count(sys);
  const double *line = reals_or_null(direction, 3, "along");
  const double *middle = reals_or_null(centre, 3, "centre");
  const double *mass = reals_or_null(masses, natoms, "masses");
  const int *n_bins = ints_or_null(bins, 3, "bins");
  if (n_bins == NULL || n_bins[0] < 1 || n_bins[1] < 1 || n_bins[2] < 1) {
    error("bins must be three counts of at least one");
  }
  SEXP out = PROTECT(allocVector(VECSXP, 12));
  double *columns[12];
  size_t made[3];
  for (int i = 0; i < 12; ++i) {
    columns[i] = real_column(out, i, (size_t)n_bins[i / 4]);
  }
  ok(seams_pore_profiles(sys, Rf_asInteger(type), n_bins[0], n_bins[1], n_bins[2], Rf_asReal(r_max),
                         Rf_asInteger(axis), line, line == NULL ? 0 : 3, middle,
                         middle == NULL ? 0 : 3, Rf_asInteger(framework), Rf_asReal(origin), mass,
                         length_or_zero(masses), columns[0], columns[1], columns[2], columns[3],
                         (size_t)n_bins[0], &made[0], columns[4], columns[5], columns[6],
                         columns[7], (size_t)n_bins[1], &made[1], columns[8], columns[9],
                         columns[10], columns[11], (size_t)n_bins[2], &made[2]),
     sys);
  UNPROTECT(1);
  return out;
}

SEXP seams_r_host_guest(SEXP ext, SEXP guest, SEXP framework, SEXP cutoff) {
  seams_system *sys = dseams_sys_of(ext);
  size_t n = 0, species = 0;
  ok(seams_host_guest(sys, Rf_asInteger(guest), Rf_asInteger(framework), Rf_asReal(cutoff), NULL,
                      NULL, NULL, NULL, 0, &n, NULL, 0, &species, NULL, 0),
     sys);
  count_of(n, "guests");
  SEXP out = PROTECT(allocVector(VECSXP, 5));
  int *guests = int_column(out, 0, n);
  int *nearest = int_column(out, 1, n);
  double *distance = real_column(out, 2, n);
  int *types = int_column(out, 3, species);
  SEXP contacts = allocMatrix(INTSXP, (int)n, (int)species);
  SET_VECTOR_ELT(out, 4, contacts);
  if (n > 0) {
    int *rows = (int *)R_alloc(n * species > 0 ? n * species : 1, sizeof(int));
    ok(seams_host_guest(sys, Rf_asInteger(guest), Rf_asInteger(framework), Rf_asReal(cutoff),
                        guests, nearest, NULL, distance, n, &n, species > 0 ? types : NULL,
                        species, &species, species > 0 ? rows : NULL, n * species),
       sys);
    for (size_t i = 0; i < n; ++i) {
      guests[i] += 1;
      if (nearest[i] < 0) {
        nearest[i] = NA_INTEGER;
        distance[i] = NA_REAL;
      } else {
        nearest[i] += 1;
      }
      for (size_t k = 0; k < species; ++k) {
        INTEGER(contacts)[i + k * n] = rows[i * species + k];
      }
    }
  }
  UNPROTECT(1);
  return out;
}

/* ---- Molecules ---------------------------------------------------- */

SEXP seams_r_molecule_centres(SEXP ext, SEXP mols, SEXP masses) {
  const seams_system *sys = dseams_sys_of(ext);
  const size_t natoms = (size_t)seams_system_count(sys);
  const int *ids = ints_or_null(mols, natoms, "molecules");
  const double *mass = reals_or_null(masses, natoms, "masses");
  size_t n = 0;
  ok(seams_molecule_centres(sys, ids, length_or_zero(mols), mass, length_or_zero(masses), NULL,
                            NULL, 0, &n),
     sys);
  double *places = scratch(3 * n);
  SEXP out = PROTECT(allocVector(VECSXP, 2));
  int *molecule = int_column(out, 0, n);
  if (n > 0) {
    ok(seams_molecule_centres(sys, ids, length_or_zero(mols), mass, length_or_zero(masses),
                              molecule, places, n, &n),
       sys);
  }
  SET_VECTOR_ELT(out, 1, matrix_of(places, n));
  UNPROTECT(1);
  return out;
}

SEXP seams_r_molecule_dipoles(SEXP ext, SEXP mols, SEXP charges) {
  const seams_system *sys = dseams_sys_of(ext);
  const size_t natoms = (size_t)seams_system_count(sys);
  const int *ids = ints_or_null(mols, natoms, "molecules");
  const double *charge = reals_or_null(charges, natoms, "charges");
  size_t n = 0;
  ok(seams_molecule_dipoles(sys, ids, length_or_zero(mols), charge, length_or_zero(charges), NULL,
                            NULL, NULL, 0, &n),
     sys);
  double *dipoles = scratch(3 * n), *units = scratch(3 * n);
  SEXP out = PROTECT(allocVector(VECSXP, 3));
  int *molecule = int_column(out, 0, n);
  if (n > 0) {
    ok(seams_molecule_dipoles(sys, ids, length_or_zero(mols), charge, length_or_zero(charges),
                              molecule, dipoles, units, n, &n),
       sys);
  }
  SET_VECTOR_ELT(out, 1, matrix_of(dipoles, n));
  SET_VECTOR_ELT(out, 2, matrix_of(units, n));
  UNPROTECT(1);
  return out;
}

SEXP seams_r_water_vectors(SEXP ext, SEXP oxygen, SEXP hydrogen) {
  const seams_system *sys = dseams_sys_of(ext);
  const int o = Rf_asInteger(oxygen), h = Rf_asInteger(hydrogen);
  size_t n = 0;
  ok(seams_water_vectors(sys, o, h, NULL, NULL, NULL, NULL, NULL, 0, &n), sys);
  double *columns[4];
  for (int k = 0; k < 4; ++k) {
    columns[k] = scratch(3 * n);
  }
  SEXP out = PROTECT(allocVector(VECSXP, 5));
  int *molecule = int_column(out, 0, n);
  if (n > 0) {
    ok(seams_water_vectors(sys, o, h, molecule, columns[0], columns[1], columns[2], columns[3], n,
                           &n),
       sys);
  }
  for (int k = 0; k < 4; ++k) {
    SET_VECTOR_ELT(out, k + 1, matrix_of(columns[k], n));
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_orientation_order(SEXP vectors, SEXP axis) {
  size_t n = 0;
  const double *triples = triples_of(vectors, &n, "vectors");
  const double *line = reals_or_null(axis, 3, "axis");
  double means[2] = {0.0, 0.0};
  SEXP out = PROTECT(allocVector(VECSXP, 3));
  double *cosine = real_column(out, 0, n);
  double *second = real_column(out, 1, n);
  ok(seams_orientation_order(triples, n, line, cosine, second, n, &means[0], &means[1]), NULL);
  memcpy(real_column(out, 2, 2), means, sizeof(means));
  UNPROTECT(1);
  return out;
}

/* ---- Displacement, reorientation and whole paths ------------------- */

/* A handle that R frees. The pointer exists before the library call, so an
   error cannot lose the object. */
#define DSEAMS_HANDLE(name, type)                                                            \
  static void name##_fin(SEXP ext) {                                                         \
    type *handle = (type *)R_ExternalPtrAddr(ext);                                           \
    if (handle != NULL) {                                                                    \
      seams_##name##_destroy(handle);                                                        \
    }                                                                                        \
    R_ClearExternalPtr(ext);                                                                 \
  }                                                                                          \
  static SEXP name##_slot(void) {                                                            \
    SEXP ext = PROTECT(R_MakeExternalPtr(NULL, install("dseams_" #name), R_NilValue));       \
    R_RegisterCFinalizerEx(ext, name##_fin, TRUE);                                           \
    UNPROTECT(1);                                                                            \
    return ext;                                                                              \
  }                                                                                          \
  static type *name##_of(SEXP ext) {                                                         \
    if (TYPEOF(ext) != EXTPTRSXP || R_ExternalPtrTag(ext) != install("dseams_" #name) ||     \
        R_ExternalPtrAddr(ext) == NULL) {                                                    \
      error("the " #name " handle is closed or of another kind");                            \
    }                                                                                        \
    return (type *)R_ExternalPtrAddr(ext);                                                   \
  }

DSEAMS_HANDLE(msd, seams_msd)
DSEAMS_HANDLE(reorient, seams_reorient)
DSEAMS_HANDLE(cv, seams_cv)

static size_t size_of(SEXP number, int least, const char *what) {
  const int value = Rf_asInteger(number);
  if (value == NA_INTEGER || value < least) {
    error("%s must be at least %d", what, least);
  }
  return (size_t)value;
}

SEXP seams_r_msd_new(SEXP n, SEXP max_lag, SEXP stride, SEXP dt, SEXP axis) {
  const size_t atoms = size_of(n, 1, "the number of atoms");
  const size_t lags = size_of(max_lag, 0, "max_lag");
  const size_t step = size_of(stride, 1, "stride");
  const double *line = reals_or_null(axis, 3, "axis");
  SEXP ext = PROTECT(msd_slot());
  seams_msd *msd = NULL;
  const seams_status status = seams_msd_create(atoms, lags, step, Rf_asReal(dt), line, &msd);
  R_SetExternalPtrAddr(ext, msd);
  ok(status, NULL);
  UNPROTECT(1);
  return ext;
}

SEXP seams_r_msd_push(SEXP ext, SEXP xyz, SEXP box) {
  seams_msd *msd = msd_of(ext);
  size_t n = 0;
  const double *places = triples_of(xyz, &n, "positions");
  const double *cell = reals_or_null(box, 9, "cell");
  ok(seams_msd_push(msd, places, n, cell, cell == NULL ? 0 : 9), msd);
  return ext;
}

SEXP seams_r_msd_curve(SEXP ext) {
  const seams_msd *msd = msd_of(ext);
  size_t n = 0;
  ok(seams_msd_curve(msd, NULL, NULL, NULL, NULL, NULL, 0, &n), msd);
  size_t *origins = (size_t *)R_alloc(n > 0 ? n : 1, sizeof(size_t));
  SEXP out = PROTECT(allocVector(VECSXP, 5));
  double *columns[4];
  for (int k = 0; k < 4; ++k) {
    columns[k] = real_column(out, k, n);
  }
  if (n > 0) {
    ok(seams_msd_curve(msd, columns[0], columns[1], columns[2], columns[3], origins, n, &n), msd);
  }
  sizes_to_column(out, 4, origins, n);
  UNPROTECT(1);
  return out;
}

SEXP seams_r_msd_fit(SEXP ext, SEXP start, SEXP end) {
  const seams_msd *msd = msd_of(ext);
  SEXP out = PROTECT(allocVector(REALSXP, 4));
  double *fit = REAL(out);
  ok(seams_msd_fit(msd, Rf_asReal(start), Rf_asReal(end), fit, fit + 1, fit + 2, fit + 3), msd);
  UNPROTECT(1);
  return out;
}

SEXP seams_r_reorient_new(SEXP n, SEXP max_lag, SEXP stride, SEXP dt) {
  const size_t vectors = size_of(n, 1, "the number of vectors");
  const size_t lags = size_of(max_lag, 0, "max_lag");
  const size_t step = size_of(stride, 1, "stride");
  SEXP ext = PROTECT(reorient_slot());
  seams_reorient *turn = NULL;
  const seams_status status = seams_reorient_create(vectors, lags, step, Rf_asReal(dt), &turn);
  R_SetExternalPtrAddr(ext, turn);
  ok(status, NULL);
  UNPROTECT(1);
  return ext;
}

SEXP seams_r_reorient_push(SEXP ext, SEXP vectors) {
  seams_reorient *turn = reorient_of(ext);
  size_t n = 0;
  const double *triples = triples_of(vectors, &n, "vectors");
  ok(seams_reorient_push(turn, triples, n), turn);
  return ext;
}

SEXP seams_r_reorient_curve(SEXP ext) {
  const seams_reorient *turn = reorient_of(ext);
  size_t n = 0;
  ok(seams_reorient_curve(turn, NULL, NULL, NULL, NULL, 0, &n), turn);
  size_t *origins = (size_t *)R_alloc(n > 0 ? n : 1, sizeof(size_t));
  SEXP out = PROTECT(allocVector(VECSXP, 4));
  double *columns[3];
  for (int k = 0; k < 3; ++k) {
    columns[k] = real_column(out, k, n);
  }
  if (n > 0) {
    ok(seams_reorient_curve(turn, columns[0], columns[1], columns[2], origins, n, &n), turn);
  }
  sizes_to_column(out, 3, origins, n);
  UNPROTECT(1);
  return out;
}

SEXP seams_r_reorient_fit(SEXP ext, SEXP start, SEXP end) {
  const seams_reorient *turn = reorient_of(ext);
  SEXP out = PROTECT(allocVector(REALSXP, 4));
  double *fit = REAL(out);
  ok(seams_reorient_fit(turn, Rf_asReal(start), Rf_asReal(end), fit, fit + 1, fit + 2, fit + 3),
     turn);
  UNPROTECT(1);
  return out;
}

/* An array of atoms by three by frames, and a matrix of nine numbers by one
   or by every frame. Gives the packed places and the two counts. */
static const double *frames_of(SEXP xyz, SEXP boxes, size_t *atoms, size_t *frames, size_t *n_boxes) {
  SEXP dim = getAttrib(xyz, R_DimSymbol), cells = getAttrib(boxes, R_DimSymbol);
  if (TYPEOF(xyz) != REALSXP || LENGTH(dim) != 3 || INTEGER(dim)[1] != 3 || XLENGTH(xyz) == 0) {
    error("positions must be a numeric array of atoms, three coordinates and frames");
  }
  if (TYPEOF(boxes) != REALSXP || LENGTH(cells) != 2 || INTEGER(cells)[0] != 9) {
    error("cell must have nine numbers for each frame, or once");
  }
  *atoms = (size_t)INTEGER(dim)[0];
  *frames = (size_t)INTEGER(dim)[2];
  *n_boxes = (size_t)INTEGER(cells)[1];
  double *out = scratch((size_t)XLENGTH(xyz));
  for (size_t f = 0; f < *frames; ++f) {
    pack(REAL(xyz) + f * 3 * *atoms, *atoms, out + f * 3 * *atoms);
  }
  return out;
}

static SEXP array_of(const double *triples, size_t atoms, size_t frames) {
  SEXP out = PROTECT(alloc3DArray(REALSXP, (int)atoms, 3, (int)frames));
  for (size_t f = 0; f < frames; ++f) {
    unpack(triples + f * 3 * atoms, atoms, REAL(out) + f * 3 * atoms);
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_unwrap(SEXP xyz, SEXP boxes) {
  size_t atoms = 0, frames = 0, n_boxes = 0;
  const double *places = frames_of(xyz, boxes, &atoms, &frames, &n_boxes);
  const size_t n = frames * 3 * atoms;
  double *paths = scratch(n);
  ok(seams_traj_unwrap_positions(places, frames, atoms, REAL(boxes), n_boxes, paths, n), NULL);
  return array_of(paths, atoms, frames);
}

SEXP seams_r_unwrap_centres(SEXP xyz, SEXP boxes, SEXP mols, SEXP masses) {
  size_t atoms = 0, frames = 0, n_boxes = 0, n_mols = 0;
  const double *places = frames_of(xyz, boxes, &atoms, &frames, &n_boxes);
  const int *ids = ints_or_null(mols, atoms, "molecules");
  const double *mass = reals_or_null(masses, atoms, "masses");
  ok(seams_traj_unwrap_centres(places, frames, atoms, REAL(boxes), n_boxes, ids, atoms, mass,
                               length_or_zero(masses), NULL, 0, NULL, 0, &n_mols),
     NULL);
  const size_t n = frames * 3 * n_mols;
  double *paths = scratch(n);
  SEXP out = PROTECT(allocVector(VECSXP, 2));
  int *molecule = int_column(out, 0, n_mols);
  ok(seams_traj_unwrap_centres(places, frames, atoms, REAL(boxes), n_boxes, ids, atoms, mass,
                               length_or_zero(masses), molecule, n_mols, paths, n, &n_mols),
     NULL);
  SET_VECTOR_ELT(out, 1, array_of(paths, n_mols, frames));
  UNPROTECT(1);
  return out;
}

/* ---- Collective variables ----------------------------------------- */

/* par is r0, d0, n, m, d_on, d_max. */
SEXP seams_r_switch(SEXP r, SEXP par) {
  const double *p = reals_or_null(par, 6, "the switch");
  const size_t n = (size_t)XLENGTH(r);
  SEXP out = PROTECT(allocVector(VECSXP, 2));
  double *weight = real_column(out, 0, n);
  double *slope = real_column(out, 1, n);
  for (size_t i = 0; i < n; ++i) {
    if (ISNAN(REAL(r)[i])) {
      weight[i] = slope[i] = NA_REAL;
      continue;
    }
    ok(seams_switch_rational(REAL(r)[i], p[0], p[1], (int)p[2], (int)p[3], p[4], p[5], weight + i,
                             slope + i),
       NULL);
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_cv_new(SEXP par, SEXP max_ring) {
  const double *p = reals_or_null(par, 6, "the switch");
  SEXP ext = PROTECT(cv_slot());
  seams_cv *cv = NULL;
  const seams_status status = seams_cv_create(p[0], p[1], (int)p[2], (int)p[3], p[4], p[5],
                                              Rf_asInteger(max_ring), &cv);
  R_SetExternalPtrAddr(ext, cv);
  ok(status, NULL);
  UNPROTECT(1);
  return ext;
}

SEXP seams_r_cv_rebuild(SEXP ext, SEXP system, SEXP type, SEXP atoms, SEXP skin) {
  seams_cv *cv = cv_of(ext);
  const seams_system *sys = dseams_sys_of(system);
  size_t n = 0;
  const int *places = places_of(atoms, seams_system_count(sys), &n, "atoms");
  ok(seams_cv_rebuild(cv, sys, Rf_asInteger(type), places, n, Rf_asReal(skin)), cv);
  return ext;
}

SEXP seams_r_cv_needs_rebuild(SEXP ext, SEXP system) {
  const seams_cv *cv = cv_of(ext);
  int stale = 1;
  ok(seams_cv_needs_rebuild(cv, dseams_sys_of(system), &stale), cv);
  return ScalarLogical(stale != 0);
}

SEXP seams_r_cv_topology(SEXP ext) {
  const seams_cv *cv = cv_of(ext);
  size_t sizes[3] = {0, 0, 0};
  ok(seams_cv_topology(cv, &sizes[0], &sizes[1], &sizes[2]), cv);
  SEXP out = PROTECT(allocVector(REALSXP, 3));
  for (int i = 0; i < 3; ++i) {
    REAL(out)[i] = (double)sizes[i];
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_cv_value(SEXP ext, SEXP system, SEXP kind, SEXP arg, SEXP gradient) {
  seams_cv *cv = cv_of(ext);
  const seams_system *sys = dseams_sys_of(system);
  const int want = Rf_asLogical(gradient) == TRUE;
  const size_t n = (size_t)seams_system_count(sys);
  double *slope = want ? scratch(3 * n) : NULL;
  double value = 0.0;
  ok(seams_cv_value(cv, sys, Rf_asInteger(kind), Rf_asInteger(arg), &value, slope,
                    want ? 3 * n : 0),
     cv);
  SEXP out = PROTECT(allocVector(VECSXP, 2));
  SET_VECTOR_ELT(out, 0, ScalarReal(value));
  if (want) {
    SET_VECTOR_ELT(out, 1, matrix_of(slope, n));
  }
  UNPROTECT(1);
  return out;
}

SEXP seams_r_cv_clause(SEXP ext, SEXP state, SEXP kind, SEXP arg, SEXP threshold, SEXP width,
                       SEXP above) {
  seams_cv *cv = cv_of(ext);
  ok(seams_cv_state_clause(cv, Rf_asInteger(state), Rf_asInteger(kind), Rf_asInteger(arg),
                           Rf_asReal(threshold), Rf_asReal(width), Rf_asLogical(above) == TRUE),
     cv);
  return ext;
}

SEXP seams_r_cv_states(SEXP ext, SEXP system, SEXP gradient) {
  seams_cv *cv = cv_of(ext);
  const seams_system *sys = dseams_sys_of(system);
  const int want = Rf_asLogical(gradient) == TRUE;
  const size_t n = (size_t)seams_system_count(sys);
  size_t states = 0;
  ok(seams_cv_states(cv, sys, NULL, 0, &states, NULL, 0), cv);
  SEXP out = PROTECT(allocVector(VECSXP, 2));
  double *chi = real_column(out, 0, states);
  const size_t length = want ? states * 3 * n : 0;
  double *slopes = want ? scratch(length) : NULL;
  if (states > 0) {
    ok(seams_cv_states(cv, sys, chi, states, &states, slopes, length), cv);
  }
  if (want) {
    SET_VECTOR_ELT(out, 1, array_of(slopes, n, states));
  }
  UNPROTECT(1);
  return out;
}

/* ---- Census of a quenched frame ----------------------------------- */

typedef struct {
  const double *xyz;
  const double *box;
} quenched_frame;

/* Gives the library the coordinates that R has worked out beforehand. */
static seams_status copy_quenched(const double *xyz, size_t n, const double *box9, size_t box_len,
                                  double *xyz_out, size_t xyz_out_len, double *box9_out,
                                  size_t box9_out_len, void *user_data) {
  const quenched_frame *frame = (const quenched_frame *)user_data;
  (void)xyz;
  (void)box9;
  (void)box_len;
  (void)n;
  memcpy(xyz_out, frame->xyz, xyz_out_len * sizeof(double));
  if (frame->box != NULL && box9_out != NULL && box9_out_len == 9) {
    memcpy(box9_out, frame->box, 9 * sizeof(double));
  }
  return SEAMS_OK;
}

/* par is cutoff, type, graph, largest ring, oxygen type, hydrogen type,
   acceptor distance and angle. */
SEXP seams_r_quenched(SEXP ext, SEXP xyz, SEXP box, SEXP par) {
  seams_system *sys = dseams_sys_of(ext);
  const size_t natoms = (size_t)seams_system_count(sys);
  const double *p = reals_or_null(par, 8, "the settings");
  size_t n = 0;
  quenched_frame frame = {triples_of(xyz, &n, "quenched"), reals_or_null(box, 9, "cell")};
  if (n != natoms) {
    error("quenched must have one row for each atom");
  }
  const size_t sizes = (size_t)p[3] + 1;
  SEXP out = PROTECT(allocVector(VECSXP, 7));
  int *raw = int_column(out, 0, natoms);
  int *quenched = int_column(out, 1, natoms);
  int *counts_raw = int_column(out, 2, 9);
  int *counts_quenched = int_column(out, 3, 9);
  int *rings_raw = int_column(out, 4, sizes);
  int *rings_quenched = int_column(out, 5, sizes);
  int *numbers = int_column(out, 6, 5);
  ok(seams_quenched_analysis(sys, copy_quenched, &frame, p[0], (int)p[1], (int)p[2], (int)p[3],
                             (int)p[4], (int)p[5], p[6], p[7], raw, natoms, quenched, natoms,
                             counts_raw, counts_quenched, rings_raw, rings_quenched, sizes,
                             numbers, numbers + 1, numbers + 2, numbers + 3, numbers + 4),
     sys);
  UNPROTECT(1);
  return out;
}
