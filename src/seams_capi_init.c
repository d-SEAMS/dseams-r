/* Copyright (c) d-SEAMS developers */
/* The libseams .Call entry points live in the main library. This
   library is linked against those symbols and registers them with R.
   The dynamic loader keeps the main library mapped for as long as this
   one is open, so the registrations are relocations rather than a cache
   of R_GetCCallable results. This library holds no finalizer. */

#include <R.h>
#include <Rinternals.h>
#include <R_ext/Rdynload.h>
#include <R_ext/Visibility.h>

#include "seams_capi_table.h"

#define SEAMS_R_DECL(name, n) extern SEXP name(void);
SEAMS_R_CALLS(SEAMS_R_DECL)
#undef SEAMS_R_DECL

attribute_visible void R_init_dseams_capi(DllInfo *dll) {
  static const R_CallMethodDef entries[] = {
#define SEAMS_R_ROW(name, n) {#name, (DL_FUNC)&name, n},
      SEAMS_R_CALLS(SEAMS_R_ROW)
#undef SEAMS_R_ROW
      {NULL, NULL, 0}};
  R_registerRoutines(dll, NULL, entries, NULL, NULL);
  R_useDynamicSymbols(dll, FALSE);
  R_forceSymbols(dll, TRUE);
}
