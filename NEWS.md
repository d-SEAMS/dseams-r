

<!-- towncrier release notes start -->

# dseams 2.20.1 (2026-12-23)

## Added

- The package builds for WebAssembly, so [webR](https://docs.r-wasm.org/webr/latest/)
  can run it in a browser. R-universe serves that build.

## Changed

- The source package bundles seams-core 2.20.1, which takes linkcell 0.8.8. No
  result changes. The
  [engine changelog](https://github.com/d-SEAMS/seams-core/blob/v2.20.1/CHANGELOG.md)
  lists what is new.

## Fixed

- On macOS `configure` takes the `rust-objcopy` that rustc ships when neither `PATH` nor Homebrew has an `llvm-objcopy`. The bundled build needs no LLVM installation there.
- On macOS the bundled chemfiles takes SQLite3 from the SDK of the compiler. With Xcode selected, the Command Line Tools installed and Homebrew's `pkg-config` on `PATH`, `configure` named the SDK of the Command Line Tools, and the C++ compile stopped in libc++'s headers.
- The package builds on Windows on ARM64. LLVM's objcopy stopped at the import
  members that rustc puts in the reader archive there. The archive refers to
  none of the symbols the build renames, so `tools/reader-symbols.sh` leaves it
  as it is.
- `DESCRIPTION` and `codemeta.json` name the day of the release.


# dseams 2.20.0 (2026-12-22)

## Changed

- The source package bundles seams-core 2.20.0. Two atoms are neighbours
  when their nearest images are strictly closer than the cutoff, and a pair
  within rounding of the cutoff is settled exactly from the stored
  coordinates. The list no longer depends on the box origin, the atom
  order or the number of threads. The
  [engine changelog](https://github.com/d-SEAMS/seams-core/blob/v2.20.0/CHANGELOG.md)
  lists the corrections to RDF bins, Steinhardt orders, SOAP and ion
  shells.
- `configure` no longer reads `DSEAMS_WITH_RGSAFEMATH`. Every engine has rgsafemath.


# dseams 2.19.0 (2026-12-19)

## Changed

- The bundled engine uses rgsafemath 0.9.0 for compensated and reproducible
  products and scaled norms. The source package includes the C++ headers
  and Rust crates for offline installation. Building it requires rustc 1.89.
- The pkg-config build checks the installed engine's rgsafemath setting.
  The CHILL+ parity tests cover compensated and reproducible products on
  both cutoff and mutual graphs.


# dseams 2.18.8 (2026-12-19)

## Changed

- Pin `seams-core` v2.18.8 (pinning `rgsafemath` v0.8.0 and `linkcell` v0.8.7).


# dseams 2.18.7 (2026-12-19)

## Added

- Add a fresh-`Rscript` subprocess test verifying CHILL+ parity under `SEAMS_PRODUCT=ozaki-ii` and `SEAMS_SUM=repro` on `ice1h.lammpstrj` and `exampleTraj.lammpstrj`.

## Changed

- Pin `seams-core` v2.18.7 (pinning `rgsafemath` v0.7.0 and fixing cross-architecture double-double ring counts with disabled FP contraction).


# dseams 2.18.5 (2026-12-17)


### Changed

- Pin `seams-core` v2.18.5 (avoiding `seams_path_nframes` PLT interposition in `bindings/cxx/seams_lang.cpp`).

### Fixed

- Wrapped `@loader_path` in backticks in `NEWS.md` so pkgdown link checking does not misparse it as a mention or URL.


# dseams 2.18.4 (2026-12-17)


### Changed

- Pin `seams-core` v2.18.4 (with optional `rgsafemath` v0.6.0 backend and `linkcell` v0.8.6) and strip `.editorconfig` from vendored `linkcell` sources so `R CMD check` passes cleanly.


# dseams 2.18.2 (2026-12-17)


### Added

- Wrap the remaining libseams entry points for brine fronts, cage labels, the C API version, per-atom fingerprints, label and ring-symmetry names, neighbour lists, q4 and q6, q6bar, ql, primitive and chordless rings, signature cages with a face-edge window, and the system box, ids, positions, atom replacement, symmetry, and types.

### Changed

- Link the libseams registrar against the main library so the loader keeps that library mapped while the registrar is loaded.
  External-pointer finalizers stay in the main library and run while that mapping is held.
- Pin `seams-core` v2.18.2 (optional `rgsafemath` v0.5.3 compensated/Ozaki-II/reproducible backend, `linkcell` v0.8.6), update bundled engine sources, and harmonize TurtleTech repository standards.

### Fixed

- Building from source no longer fails in an `en_US.UTF-8` locale on Ubuntu 26.04 with "comm: file 1 is not in sorted order"; `tools/vendor.sh` sorts and compares the engine symbol lists in the C locale. ([#28](https://github.com/d-SEAMS/dseams-r/issues/28))
- On Windows the registrar loads with its own directory on the library search path, so its import of the main library resolves.
- On macOS the registrar finds the main library by the install name `@loader_path/dseams.so`.
- Reject an impossible ring or monolayer depth, and a coordinate matrix whose length is not three times its row count.


# dseams 2.16.3 (2026-12-05)

## Added

- Expose certified periodic Voronoi volumes, surface areas, image-resolved faces
  and vertices through the native R interface.
- Expose directed donor-hydrogen-acceptor geometry with stable atom IDs and
  streaming intermittent and continuous hydrogen-bond lifetime curves through
  the native R interface.

## Fixed

- Accept quoted readcon release versions with TOML comments and reject versions
  older than the required release, including its prereleases.
- Exercise absolute and drive-relative Windows paths in the bundled-reader
  portability checks without hiding the shell from PATH.
- Link the public readcon frame counter directly for CON and convel trajectories
  instead of resolving symbols across the engine's shared libraries at runtime.


# dseams 2.16.2 (2026-12-05)

## Changed

- Build against d-SEAMS 2.16.2, including the lower-memory dense ring census and summed smooth ring counts.


# dseams 2.16.1 (2026-12-03)


### Added

- Add a runnable R vignette that counts hydrogen-bonded water pairs and shows why the frame needs hydrogen coordinates.
- Add an R tutorial that plots the oxygen RDF and axial density and checks the first-shell coordination against the running curve.

### Fixed

- Link the LinkCell exception implementation into the bundled library.


# dseams 2.16.0 (2026-12-02)

## Changed

- Build the source package with the matching libseams engine, including the periodic Voronoi implementation.


# dseams 2.15.0 (2026-11-30)

* `tools/vendor-readers.sh` refuses a readcon-core tree older than
  0.16.2. The manifest it installs is `tools/readcon-Cargo.toml`, which
  always records 0.16.2, so the version is taken from that tree's own
  Cargo.toml first. The wrap revision and `READCON_SRC` both go through
  this check.
* The comment-only `compiler_compat.hpp` rejection test writes that
  header and the generated shell script with LF line endings. It passes
  only when `vendor.sh` exits 1, reports that the header has no
  `SEAMS_EH_EXPORT` branch to extend, and leaves the header unchanged.
* The bundled compile defines `SEAMS_EH_STATIC`. `gen::mic::RangeError`
  and `pore::BoxError` are then part of this package, so the Windows
  link no longer looks for their vtables in a separate libyodaLib.
* `tools/vendor.sh` requires the `#elif defined(SEAMS_EH_STATIC)`
  directive followed by `#define SEAMS_EH_API` in `compiler_compat.hpp`.

* The bundled engine is now seams-core 2.15.0 (smooth collective
  variables in the engine; a linked build links an installed linkcell
  directly).
* The bundled compile lists `pore`, `smooth_cv` and
  `exception_typeinfo` with the other engine objects, so the C API
  pore and collective-variable entry points link.
* `dseams_features()` reports the readers of the engine this build
  calls. A linked build asks that library, so the flags follow the
  engine it was linked to.
* `nframes()` counts `.con` frames through the C API library. A linked
  build no longer binds that call to the language counter, which
  reports no frames for a readcon file.
* `nframes()` counts a `.convel` file with readcon-core. The engine
  counter accepts `.con` only, and a file it cannot count stops
  instead of returning zero.
* Install-hardening tests find the package source from the srcref of
  `nframes` when the walk from the test directory and from `00_pkg_src`
  finds neither `configure` nor that copy. covr's installed run has
  neither.
* `codemeta.json` is listed in `.Rbuildignore` again, so the built
  source has no top-level copy. The install test parses
  `tests/testthat/codemeta.json` with base R. That file is the same
  document as the checkout copy, and the two must match when both
  are visible.
* `configure.win` stops when `R_HOME` is unset, and when `R_HOME/bin/R`
  is not executable. It does not call `R` on `PATH` to choose an
  `R_HOME`.

* `--test-log` compares a bundled test log with the latest recorded
  bundled-check summary in the rOpenSci draft: the last testthat totals
  line after the last "The testthat run inside the bundled check
  printed". The first totals line after an earlier copy of that sentence
  is a previous run.
* The submission checks live in `inst/check-submission.R`, which the
  install keeps. `tools/check-submission.R` sources that file and stays
  the command-line entry. The test of recorded testthat summaries
  sources the installed file and builds its own draft, so it runs when
  `tools/` is not beside the test.
* `tools/check-submission.R` rejects a testthat summary in
  `cran-comments.md` or the rOpenSci draft that reports failures or
  warnings. `--test-log`, or `DSEAMS_TEST_LOG`, holds the draft's
  bundled-check summary to the last summary in that log.
* Portability tests that read `tools/` and `src/` use the source tree
  named by the srcref of `nframes` when the walk from the test directory
  and from `00_pkg_src` finds none. covr's installed run has no
  `00_pkg_src`.

* The checks that run `configure` and `configure.win` clear link-selection
  variables, then export only the values set for that run. A linked
  `R CMD check` exports `SEAMS_LIBDIR`, and `system2(env=)` left it set,
  so `configure.win` refused before the vendored-tree check. On Windows
  that `env` string is an argument of `sh` and the command exits 127.
  The same checks accept `R_HOME/bin/R.exe` when `R_HOME/bin/R` is absent.

* `codemeta.json` records the same version, licence, and authors as
  DESCRIPTION. Each `aut`, `ctb`, `cph`, and `cre` role is listed, and
  a holder with no family name is an Organization.
* After `tools/vendor.sh`, configure checks the vendored sentinels again
  and stops, naming each file that is still missing, instead of writing
  `src/Makevars` for an incomplete tree.
* `inst/COPYRIGHTS` lists every copyright holder named by the vendored
  sources. `Authors@R` gives each of them role `cph`, and `LICENSE.note`
  names each one. `tools/check-copyright-holders.py` fails when a
  vendored notice is missing from that list.
* `configure` stops when `R_HOME` is unset, and when `R_HOME/bin/R` is
  not executable. It does not call `R` on `PATH` to choose an `R_HOME`.
* The vendored chemfiles build uses a new `chemfiles-build.XXXXXX`
  directory under `src` for that build, and removes it afterwards.
  `$(TEMP)/dseams-chemfiles-build` is not used, so two installs do not
  share one cmake build directory. `cleanup` and `cleanup.win` remove
  a directory that a stopped build leaves behind.

* `configure.win` refuses `SEAMS_LIBDIR` and `DSEAMS_SYSTEM_ENGINE`.
  Windows builds only the bundled engine. `cleanup.win` removes
  `src/rust-target.mk` and the object files, reader build trees and
  `src/Makevars` that a Windows build writes. R runs `cleanup.win`
  instead of `cleanup`.

* `License` stays `MIT + file LICENSE`, and `License_restricts_use` is
  `yes`. File `LICENSE` names the restricted components whose terms
  `LICENSE.note` quotes: `abinitplugin.c` may not be part of a
  closed-source project, and `ply.c` and `ply.h` may not be sold.
* `Authors@R` credits Olaf Lenz for `vtfplugin.c`, beside Henri Menke.
  `LICENSE.note` names the copyright holders and credited authors that
  vendored source headers name. `tools/check-header-authors.py` fails
  when one of those names is absent from `Authors@R` and from
  `LICENSE.note`.
* `configure` and `configure.win` read one list, `tools/vendored-sentinels`,
  and run `tools/vendor.sh` when any entry is missing, including
  `src/readcon-core/Cargo.toml`, `src/chemfiles/src/Trajectory.cpp` and
  `inst/extdata/tiny.pdb`. `configure.win` applies the bundled requirements
  on rustc >= 1.88, cargo, cmake >= 3.15 and objcopy, stops when the
  readcon crate checksum is absent, stops when `src/Makevars.win` does
  not carry `Version` from DESCRIPTION, and records the cargo, cmake and
  objcopy it found in `src/rust-target.mk`.
* The R API page says a linked engine reads only the formats its seams-core
  build enabled, and gives the `meson setup` line with the chemfiles and
  readcon readers required, as the linked CI job builds it.
* The bundled `FormatFactory.cpp` includes `<type_traits>` before
  `chemfiles/formats/MMTF.hpp`, as `MMTF.cpp` does, so neither source
  that reaches mmtf-cpp's msgpack-c depends on another header for
  `std::remove_volatile` (missing through libc++'s headers).
* `tools/reader-symbols.sh` picks the ELF, Mach-O or COFF symbol names
  from the magic number of the first object in the archive instead of
  from `uname`, so an archive built for another platform gets that
  platform's names, and an archive with no such object is an error.
  `--format ARCHIVE` prints the format it reads.
* The checked `sprintf` wrappers of the bundled readers clamp the object
  size to `INT_MAX` before calling `vsnprintf`. Darwin's `__sprintf_chk`
  passes `(size_t)-1` for an unknown size, for which `vsnprintf` returned
  -1 and wrote nothing. A negative `vsnprintf` count is now an R error.
* On macOS the bundled readers need LLVM's `llvm-objcopy`: GNU objcopy
  does not rewrite Mach-O archives. `configure` takes it from `PATH`, else
  from Homebrew's keg-only `llvm` (`brew --prefix llvm`, or
  `/opt/homebrew/opt/llvm/bin` and `/usr/local/opt/llvm/bin` when `brew`
  is not on `PATH`), and stops when the program it chose does not report
  LLVM in `--version`.
* The linked CI jobs configure seams-core with chemfiles and readcon-core
  enabled, so `meson setup` stops instead of building an engine without
  them. The engine they build registers the same 58 chemfiles formats as
  the bundled copy, the 37 VMD molfile readers among them.
* The shared library loses its debug sections after linking, through the
  debug-only strip command in R's `Makeconf` (`strip --strip-debug`,
  `strip -S` on macOS). The symbol table, every reader and every format
  stay; `DSEAMS_KEEP_DEBUG=1` keeps the debug sections.
* The bundled chemfiles carries every seams-core chemfiles patch, not
  only the mmCIF, MOL2 and frame-visit ones. `tools/vendor-readers.sh`
  applies them in the order seams-core's `ChemfilesDep.cmake` uses and
  stops when the pinned seams-core has a patch it does not apply. The
  LAMMPS Data reader reports an unknown header line instead of looping,
  readers of hostile files check their sizes, counts and indices (in
  chemfiles and in its molfiles, TNG, mmtf-cpp and gemmi sources), and
  `span` builds under `NDEBUG`. The molfile readers come from seams-core's
  molfiles patch, which registers the same 33 formats as before plus the
  DESRES `.dms`, Gromacs `.g96`, CPMD 3.x output (`.out`) and Gaussian
  log readers. `tools/chemfiles-molfiles.py` now checks that plugin list
  and keeps the MinGW and MMTF edits. The DESRES reader links SQLite3,
  which `SystemRequirements` names.
* The cubic-ice test runs instead of skipping when `DSEAMS_ROOT` has no
  `input/traj/mW_cubic.lammpstrj` (seams-core moved that file out of git
  into the Hugging Face dataset `d-SEAMS/seams-core-inputs`). The test
  helper uses a copy in `$DSEAMS_ROOT/input/traj` or `DSEAMS_INPUT_CACHE`,
  else `$DSEAMS_ROOT/input/fetch.py` when `DSEAMS_ROOT` and `python3` are
  there, else `download.file()` into `DSEAMS_INPUT_CACHE` or the session
  temp directory, and checks the SHA-256 pinned by seams-core v2.14.2. A
  local copy with another digest, a failing `fetch.py`, a failed download
  or a different digest fails the test. Only with no local source does the
  test skip, on CRAN and when huggingface.co is unreachable, and it says
  why; `DSEAMS_REQUIRE_DATA=1` turns that skip into an error.
* `LICENSE.note` quotes the terms of `abinitplugin.c` (Rob Lahaye) and of
  `ply.c` and `ply.h` (Greg Turk, Georgia Institute of Technology) as their
  headers give them, `inst/AUTHORS` names their authors, and DESCRIPTION
  lists the holders of the molfile files that carry their own terms in
  `Authors@R` and `Copyright`.
* `LICENSE.note` lists `tngplugin.cxx` under BSD with TNG's terms, the
  LGPL-2.1-or-later TNG developer scripts, the Apache-2.0
  `iralib_interf.h` (Miha Gunde) in the engine, and the named holders of
  the vendored crates; `either` 1.19.0 names none upstream, and
  `inst/AUTHORS` credits its author, Ulrik Sverdrup. `Authors@R` adds Henri
  Menke (`vtfplugin.c`) and Miha Gunde. `tools/audit-licence-headers.py`
  also reports credited authors that `inst/AUTHORS` does not name.
* The vendored `linkcell` and `minimage` crates no longer ship their
  `CITATION.cff`, which R CMD check reports as a CITATION file outside
  `inst/`. Their author, Rohit Goswami, is listed for both crates in
  `inst/AUTHORS`, and their licences stay in `LICENSE.note`.
* `tools/vendor-readers.sh` stops when a vendored crate still has a
  dotted path or a path ending in `.d` after its removal list runs.
  R CMD build hides the first and drops the second (its exclude pattern
  `^src/.*\.d$`), and a checksum that still lists such a file makes the
  offline cargo build stop.
* The bundled chemfiles writes its generated `config.h` and `exports.h`
  with LF line endings on every platform. `configure_file()` without
  `NEWLINE_STYLE` writes through a text-mode stream, which is CRLF on
  Windows, and R CMD check there reported both headers under
  `src/chemfiles-install`. `tools/chemfiles-lf-headers.py` sets
  `NEWLINE_STYLE LF` on `config.h` and passes the export header through
  one more `configure_file(@ONLY NEWLINE_STYLE LF)`.
* `inst/AUTHORS` and `LICENSE.note` name the Rust standard library,
  compiler-rt, libm, and the other crates rustc archives into
  `libreadcon_core.a` that the vendor tree does not already list.
  Their licence texts are in `inst/licenses/readcon-sysroot`.
* The bundled chemfiles and readcon-core static libraries are built with
  `-DNDEBUG`. The CMake Release flags had replaced CMake's default, so
  `assert` stayed in `libchemfiles.a`. readcon-core's release profile
  leaves Rust debug assertions and overflow checks off, and the cargo
  line passes `-DNDEBUG` to a C file it compiles.
* `tiny.mae` and `tiny.mmtf` are one water molecule shipped with the
  package. The Maestro plugin and the MMTF reader return that water.
  The portability tests read these files, so they run from an installed
  package as well as from the source tree.
* On Windows, readcon-core is built for the Rust GNU target of the
  Rtools compiler: `aarch64-pc-windows-gnullvm` when the compiler's
  `-dumpmachine` names aarch64, else `x86_64-pc-windows-gnu`.
  `RUST_TARGET` still overrides it. `configure.win` stops with the
  `rustup target add` command to run when that target's standard
  library is missing, and CMake is run with the "Unix Makefiles"
  generator so it uses the MinGW compilers instead of Visual Studio.
* The bundled chemfiles builds with CMake 4. CMake 4 refuses a
  `cmake_minimum_required()` below 3.5, and chemfiles 0.10.4 and the
  libraries it unpacks from `external/*.tar.gz` (zlib, lzma, bzip2, fmt,
  toml11, tng, molfiles, pugixml, mmtf-cpp) asked for 2.8 to 3.5.
  `tools/chemfiles-cmake-floor.py` rewrites each of those 15 calls to
  `VERSION 3.5...3.10` when the readers are vendored and refuses a tree
  that still has one below; a test checks the shipped tree. The policy
  version stays below 3.22, so every chemfiles target compiles with the
  same flags as before. All formats and molfile plugins are kept.
* `LICENSE.note` and `inst/AUTHORS` record the copyright headers on
  `hoomdplugin.c` (Axel Kohlmeyer, 2009) and `plyplugin.cxx` (the
  University of Illinois, 1995-2016). Both are distributed under the
  UIUC licence that chemfiles vendors with the VMD molfile plugins.
  `plyplugin.cxx` includes `ply.c` and is not compiled; the "not sold"
  condition on `ply.c` would apply if it were.
* The bundled readers' symbol rewrite also covers `vprintf` and
  `__vprintf_chk`, which write to the R console and return 0. On
  Windows the UCRT `__acrt_iob_func` and its dllimport slot are
  rewritten too; stdin still comes from the C runtime. On macOS the
  rewrite uses the Mach-O names, which carry one more leading underscore
  (`___printf_chk`, `__ZSt4cout`).
  `tools/reader-symbols.sh --print-map FORMAT` prints the rename list
  for one object format and stops on a duplicate source name.

# dseams 2.14.2 (2026-11-24)

- The bundled engine uses Linkcell for neighbour lists. R source packages carry the Rust dependencies for offline installation.
- `read_frame()` reports an error when an empty file yields a frame with zero atoms.
- `nframes()` uses the core C API for CON files in bundled and linked-engine installs.

* Register the C `.Call()` entry points under their `seams_r_*` symbol
  names so `cpp11::cpp_register()`, `pkgload::load_all()`, and
  `testthat::test_local()` regenerate `src/cpp11.cpp` without symbol
  mismatches.
* Name Ruhila Goswami (`ctb`, ORCID 0000-0002-5443-9356) in the README,
  with the same role and ORCID as DESCRIPTION.
* Set the contributor name in package metadata to Ruhila Goswami.
* Rewrite vendored crate checksums after the hidden files are removed.
  Cargo hashes every path named in those checksums, and a missing path
  stops the offline build of readcon-core.
* Bundle readcon-core and patched chemfiles in the source package. A
  default install reads CON files and the chemfiles formats the engine
  reads, including PDB and GRO, and the source tarball builds those
  libraries without a network connection. Building the bundled copy
  needs GNU make, Cargo, rustc >= 1.88, cmake >= 3.15, and objcopy (or
  llvm-objcopy), all named in `SystemRequirements`. Cargo and CMake run
  at most two jobs, and Cargo writes nothing under the user's home.
* The bundled chemfiles also builds every VMD molfile plugin that
  chemfiles lists as compilable and whose reader returns atoms, so
  `read_frame()` reads 30 more formats, among them PQR, XSF, Gaussian
  cube, AMBER7 restart and parm7, CHARMM coordinates, Maestro, VTF,
  DESRES trajectories, and VASP POSCAR, OUTCAR, XDATCAR and vasprun.xml.
  `tools/chemfiles-molfiles.py` enables them on every vendor. Counting
  frames no longer passes a null timestep to a plugin, and an empty file
  or a plugin that finds no atoms is an error instead of a crash.
* `inst/AUTHORS` names the authors of readcon-core, every vendored Rust
  crate, chemfiles, and the libraries chemfiles bundles, and
  `LICENSE.note` gives each one's licence. The `Copyright` field of
  DESCRIPTION points to both.
* `LICENSE.note` and `inst/AUTHORS` list each vendored file whose
  licence or copyright holder differs from its library's: in the VMD
  molfile plugins, `abinitplugin.c` (open-source use only), the D. E.
  Shaw Research BSD-3-Clause files, Georgia Tech's `ply.c` (not to be
  sold) and the Regents of the University of California's `ReadPARM.h`,
  and in the other bundled libraries, the copied code and documentation
  under other terms. `LICENSE.note` states the conditions these place on
  redistribution.
* Restore reader guidance for source and linked-engine installs, native
  object ownership, and the complete R language-task example.
* Redirect the former standalone print and summary reference pages to their
  consolidated API topics.
* Rewrite the README, the vignette, and the help pages around reading one
  frame and reading the data frames that come back. Every exported
  function has a runnable example.
* `print()` on a frame reports `atoms` instead of `nop`. `summary()` on
  a system handle reports the loaded frame.
* Give the site favicon an SVG media type that browsers accept.
* Publish the srr standards note and link it from the navbar as
  rOpenSci standards.

# dseams 2.14.1 (2026-11-17)

* Update the bundled d-SEAMS engine to seams-core 2.14.1.
* Scale neighbour searches across OpenMP threads.
* Copy less data during ring and cage searches.
* Use fewer CPUs for engine calls when other processes keep the machine busy.
* Preserve the caller's thread-affinity settings and restore temporary worker
  placement after each analysis.
* Reuse large freed buffers between analyses on glibc to reduce run-to-run
  timing variation. Set `SEAMS_MALLOC_TUNE=0` to retain the process defaults.
* Fix races in k-nearest-neighbour construction and concurrent ring and cage
  diagnostics.

# dseams 2.14.0 (2026-11-17)

* Initial package release.
* Classify ice with CHILL+ (`chill_plus`), count primitive rings
  (`primitive_rings`), find hexagonal and double-diamond cages (`cages`,
  `signature_cages`), and compute Steinhardt parameters (`steinhardt`,
  `q4_q6`) and shell symmetry labels (`symmetry`) on one LAMMPS or XYZ
  frame.
* The engine is the bundled copy of the seams-core tag `v2.14.0`.
  Installing the source package does not use the network; an install from
  git copies or downloads that tag, as pinned in `tools/seams-core.ref`.
* `DSEAMS_SYSTEM_ENGINE=1` links an installed seams-core through
  pkg-config, and `SEAMS_LIBDIR` links a seams-core build tree.
* The package has its own repository, <https://github.com/d-SEAMS/dseams-r>.
