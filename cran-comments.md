## Submission

New submission.

The package compiles a copy of the d-SEAMS engine (C++20, in `src/seams`)
together with the R glue, readcon-core, and patched chemfiles 0.10.4.
`tools/vendor.sh` makes that copy from the seams-core release named in
`tools/seams-core.ref` when the source package is built. The tarball carries the engine, the vendored readcon-core crates, and
chemfiles, so installation runs offline. Building the bundled copy needs
GNU's Not Unix (GNU) make, Cargo, rustc >= 1.91.1 (on Windows with the
`x86_64-pc-windows-gnu` target, which R's MinGW toolchain links), cmake >=
3.15, objcopy (or llvm-objcopy), and SQLite3, which chemfiles' DESRES `.dms`
reader links, as `SystemRequirements` states. Cargo and CMake run with at most
two jobs, and Cargo's home is a directory inside the package build, removed
afterwards. In the copy, `[[nodiscard]]` is removed (the upstream build
silences those warnings with `-Wno-unused-result`) and the engine's console
output and `exit` go through `src/dseams_r_io.cpp` to `Rprintf`/`REprintf` and
an R error. The same file provides the symbols the bundled readers would
otherwise resolve to `abort`, `exit`, and the C and C++ consoles. On macOS that
rewrite requires LLVM's objcopy, since GNU objcopy handles Executable and Linkable Format (ELF) rather than
Mach-O archives. rustc includes LLVM's as `rust-objcopy`, and `configure` takes
it when no `llvm-objcopy` is installed.

`molfiles/src/ply.c` and `molfiles/src/ply.h` (Georgia Institute of
Technology, 1998) permit use, copying, modification, and distribution
on condition that the software is not sold. Both files are bundled without
being compiled. `molfiles/src/plyplugin.cxx` includes `ply.c`, so that
condition would apply if plyplugin were compiled. plyplugin is excluded from
the compiled list. `LICENSE.note` states this. DESCRIPTION keeps
`License: MIT + file LICENSE` and sets `License_restricts_use: yes`.
File `LICENSE` names those restricted components. `Authors@R` credits
Olaf Lenz for `vtfplugin.c` as well as Henri Menke.

## Checks of the 2.16.0 submission tarball

The [source release job](https://github.com/d-SEAMS/dseams-r/actions/runs/47049274265/job/144056774618)
ran `R CMD check --as-cran --no-manual` on Ubuntu 26.04.1 long-term support (LTS),
x86_64, with R 4.6.2 and GCC 15.2.0. The job used the bundled engine
and Rust 1.100.1. It checked the same source tarball that is attached to
the [2.16.0 release](https://github.com/d-SEAMS/dseams-r/releases/tag/v2.16.0).

```text
dseams_2.16.0.tar.gz
SHA-256: 962fcbd78d8d9028406ab76016d1f3fdc5fae885c07cf5a707021363e2a1cb7b

0 errors | 0 warnings | 1 note

* checking CRAN incoming feasibility ... NOTE
New submission
Size of tarball: 10122806 bytes

[ FAIL 0 | WARN 0 | SKIP 2 | PASS 981 ]
```

The source archive carries the engine, the reader sources, and the
vendored Rust crates so the package can build offline. The two test
skips are comparisons that need the separately built seams executable
and C++ oracle. The bundled package check exercised the cubic-ice
trajectory with the expected SHA-256
`66d854880bb9431abc9eb25d68b0622d94a0160dd03e1ac7d636343d9830485d`.
CI supplies that trajectory from the engine checkout. A run on the R package archive (CRAN)
without the optional trajectory skips the data-dependent comparison.

No reverse dependencies exist for this initial submission. The
examples and tests run with at most two threads when
`_R_CHECK_LIMIT_CORES_` is set.
