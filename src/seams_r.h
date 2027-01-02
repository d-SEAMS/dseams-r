/* Copyright (c) d-SEAMS developers */
/* What the .Call files over seams.h share. */
#ifndef DSEAMS_SEAMS_R_H_
#define DSEAMS_SEAMS_R_H_

#include <Rinternals.h>

#include "seams.h"

/* The library handle of a dseams_system, or an R error when it has none. */
seams_system *dseams_sys_of(SEXP ext);

/* An R error with the text that the library keeps for a handle, or for the
   calling thread when the handle is NULL. */
void dseams_die(const void *handle);

#endif
