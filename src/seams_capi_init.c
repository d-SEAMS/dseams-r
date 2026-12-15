/* Copyright (c) d-SEAMS developers */
/* The libseams .Call entry points live in the main library. This
   library resolves the pointers R_init_dseams published and registers
   them with R. It holds no finalizer. */

#include <R.h>
#include <Rinternals.h>
#include <R_ext/Rdynload.h>
#include <R_ext/Visibility.h>

#include "seams_capi_table.h"

#define SEAMS_R_COUNT_ONE(name, n) +1
enum { SEAMS_R_N = 0 SEAMS_R_CALLS(SEAMS_R_COUNT_ONE) };

/* R_registerRoutines copies these pointers. The array keeps them for
   the life of this library. */
static DL_FUNC seams_r_cached[SEAMS_R_N];

attribute_visible void R_init_dseams_capi(DllInfo *dll) {
  static R_CallMethodDef entries[SEAMS_R_N + 1];
  int i = 0;
#define SEAMS_R_ROW(fn, arity)                                     \
  do {                                                             \
    seams_r_cached[i] = R_GetCCallable("dseams", #fn);             \
    entries[i].name = #fn;                                         \
    entries[i].fun = seams_r_cached[i];                            \
    entries[i].numArgs = (arity);                                  \
    ++i;                                                           \
  } while (0);
  SEAMS_R_CALLS(SEAMS_R_ROW)
#undef SEAMS_R_ROW
  entries[i].name = NULL;
  entries[i].fun = NULL;
  entries[i].numArgs = 0;
  if (i != SEAMS_R_N) {
    error("the C API table registered %d routines", i);
  }
  R_registerRoutines(dll, NULL, entries, NULL, NULL);
  R_useDynamicSymbols(dll, FALSE);
  R_forceSymbols(dll, TRUE);
}
