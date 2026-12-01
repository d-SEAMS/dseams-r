# Contributing to dseams

This repository holds the R package. The engine it binds is
[seams-core](https://github.com/d-SEAMS/seams-core); its
[contributing guide](https://github.com/d-SEAMS/seams-core/blob/main/CONTRIBUTING.md)
and the [code of conduct](CODE_OF_CONDUCT.md) apply here. Engine bugs go
to seams-core, bugs in the R interface to
<https://github.com/d-SEAMS/dseams-r/issues>.

## Checks

`src/seams` and `inst/extdata` are produced by `tools/vendor.sh` from a
seams-core source tree (`SEAMS_CORE_SRC`, or the revision in
`tools/seams-core.ref`, which it downloads). They are not stored in git.
`configure` and `configure.win` run that script when an entry in
`tools/vendored-sentinels` is missing.

```sh
# SEAMS_CORE_SRC names a seams-core source tree.
sh tools/vendor.sh "$SEAMS_CORE_SRC"
R CMD build .
DSEAMS_ROOT="$SEAMS_CORE_SRC" R CMD check --as-cran dseams_*.tar.gz
```

`pixi run vendor`, `pixi run build` and `pixi run check` do the same in an
environment that has R and every package in Suggests.

A new engine source file is listed once in the `seams/*.o` block of
`src/Makevars.in` and once in `src/Makevars.win`.

Use at most two compile jobs (`MAKEFLAGS=-j2`). Tests and examples use at
most two OpenMP threads when `_R_CHECK_LIMIT_CORES_` is set.

Coverage of the R sources:

```r
covr::package_coverage()
```

The C++ engine is covered by the seams-core tests. `covr` reports the R
functions and the small amount of glue that R executes.

## Releases

Record user-facing changes as fragments in `changelog.d/`. Once seams-core
has tagged its release, run `cog bump --version X.Y.Z` with that version.
The hooks synchronize the engine pin and package metadata and build
`NEWS.md` with Towncrier. Push the release commit and tag to start the
GitHub source-package build.
