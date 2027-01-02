# R

`dseams` is the R package for one trajectory frame. It reads a LAMMPS
dump, an XYZ file, a CON file, or a chemfiles trajectory and returns
data frames. The function reference,
with a runnable example on every page, is
<https://r.dseams.info/reference/>.

[R-universe](https://d-seams.r-universe.dev/dseams) has packages for macOS
and Windows, on Intel and ARM64, that need no compiler:

```r
install.packages(
  "dseams",
  repos = c("https://d-seams.r-universe.dev", "https://cloud.r-project.org")
)
```

It has one for WebAssembly too. In
[webR](https://docs.r-wasm.org/webr/latest/), install it with

```r
webr::install(
  "dseams",
  repos = c("https://d-seams.r-universe.dev", "https://repo.r-wasm.org")
)
```

To build from source:

```r
install.packages("remotes")
remotes::install_github("d-SEAMS/dseams-r")
```

That needs a C++20 compiler, GNU make, Cargo, rustc >= 1.91.1, cmake >= 3.15,
objcopy (from GNU binutils, or llvm-objcopy) and SQLite3. On macOS the
objcopy that a rustup toolchain brings is enough. The package
compiles the engine, readcon-core, and chemfiles as it installs.

## Arithmetic

The bundled build includes rgsafemath 0.28.1. The engine uses FP64 products
and left-to-right sums by default. Run an R script in a separate process
for each mode. For example, save the classification example from the
README as `ice.R` and run

```bash
SEAMS_PRODUCT=dot2 SEAMS_SUM=neumaier Rscript --vanilla ice.R
SEAMS_PRODUCT=repro SEAMS_SUM=repro Rscript --vanilla ice.R
```

Both commands should report 128 hexagonal ice sites. The second needs
a build with reproducible products and rgsafemath 0.7.0 or newer.
For a system installation, check `pkg-config --variable=rgsafemath_version seams`.
Older installations may omit this field.

## Installing from source

A source tarball made by `R CMD build` carries the engine sources, vendored
readcon-core, LinkCell and rgsafemath crates, and patched chemfiles, and installs without a
seams-core checkout or a network connection. In a git checkout,
`configure` copies them from `SEAMS_CORE_SRC` (or `DSEAMS_ROOT`), or downloads
the revision in `tools/seams-core.ref`. Set `DSEAMS_NO_DOWNLOAD=1` when the
build must use a local source tree.

To link an existing engine of the same version instead of compiling the
bundled copy:

```bash
# seams, seams-lang and readcon-core are installed
DSEAMS_SYSTEM_ENGINE=1 R CMD INSTALL .

# libseams and libseams_lang are in a seams-core build tree
DSEAMS_ROOT=/path/to/seams-core \
  SEAMS_LIBDIR=/path/to/seams-core/build/bindings \
  R CMD INSTALL --preclean .
```

`SEAMS_LIBDIR` names the directory containing `libseams_lang`.
`DSEAMS_ROOT` supplies both headers and the default location of `libseams`.
`SEAMS_INCLUDE`, `SEAMS_H_DIR`, and `SEAMS_SO_DIR` override those locations.
The linked build also links the public readcon frame counter for CON and
convel files. Configure finds `libreadcon_core` beside the installed engine,
in its Meson build tree, or via pkg-config. Set `SEAMS_READCON_LIBDIR` when
the reader library is in another directory. Use `--preclean` when changing
between bundled and linked builds so R does not reuse objects compiled for
the other mode.

A linked engine requires readcon and reads the other formats its build
enabled. The bundled copy
always compiles the chemfiles readers (with the VMD molfile plugins) and the
readcon `.con` readers. seams-core turns both on only when their dependencies
are found (`with_chemfiles` and `with_readcon` default to `auto`), so build
the engine you link with both required, as the linked CI job does:

```bash
meson setup build -Dwith_chemfiles=enabled -Dwith_readcon=enabled
meson compile -C build
```

## Read a frame

```r
library(dseams)
path <- dseams_example("ice1h.lammpstrj")
nframes(path)
frame <- read_frame(path, type = -1L)
head(positions(frame))
```

`read_frame()` returns a `dseams_frame`. `positions()` is a numeric
matrix with columns `x`, `y`, and `z` in the units of the file.
`nframes()` is the frame count. A LAMMPS dump counts timesteps. An XYZ
file is counted from its header. With chemfiles compiled in, PDB, GRO,
DCD, and the other chemfiles 0.10 formats use the chemfiles step count.
With readcon-core compiled in, a `.con` file is counted through the
engine and a `.convel` file is counted through readcon-core. The engine
counter accepts `.con` only.

`dseams_features()` is a named logical vector, `lammps`, `xyz`,
`chemfiles`, and `readcon`. The first two are always `TRUE`.

`type = 0` guesses oxygen (LAMMPS type 2, otherwise type 1). A positive
type keeps that species. A negative type keeps every atom.
`ice1h.lammpstrj` is oxygen only, so `type = -1` and the guessed oxygen
type both keep all 128 sites. In `exampleTraj.lammpstrj`, type 2 is
oxygen and type 1 is hydrogen.

`print()` on a frame reports the frame index and the atom count.
`summary()` adds the file and the type filter.

## CHILL+

```r
ice <- chill_plus(frame)
table(ice$name)
```

The result is a data frame with columns `atom`, `type`, `label`, and
`name`. `print()` counts the names. It does not print the rows. On this
cell the count is 128 `hexagonal`.

| `name` | Meaning |
| --- | --- |
| `cubic` | Cubic ice, Ic |
| `hexagonal` | Hexagonal ice, Ih |
| `interfacial` | Ice-like, and not cubic or hexagonal |
| `clathrate` | Clathrate |
| `interClathrate` | Interfacial clathrate |
| `water` | Liquid or amorphous |
| `unclassified` | None of the above |
| `reCubic` | Reclassified as cubic ice by q6 |
| `reHex` | Reclassified as hexagonal ice by q6 |

`graph = "cutoff"` (the default) bonds every pair closer than `cutoff`
angstrom. `graph = "mutual"` keeps the mutual four nearest neighbours
inside `cutoff + 1.5`. `rule = "chill+"` is the published rule.
`rule = "ovito-chill+"` averages q3 over the whole shell and skips the
interfacial-neighbour test.

On `exampleTraj.lammpstrj`, oxygen type 2, the cutoff list gives 9
`interClathrate` and 241 `water`. The mutual list gives 1 `clathrate`,
7 `interClathrate`, and 242 `water`.

Nguyen, A. H. and Molinero, V. (2015). Identification of clathrate
hydrates, hexagonal ice, cubic ice, and liquid water in simulations:
the CHILL+ algorithm. The Journal of Physical Chemistry B 119,
9369-9376. <https://doi.org/10.1021/jp510289t>

## Rings

```r
primitive_rings(frame, graph = "cutoff", max_depth = 6L)
```

The result has columns `size` and `n`. Ice Ih on the cutoff graph has
256 rings of size 6. The default graph is `"mutual"`, not `"cutoff"`.
On the mixed frame the mutual list, kept out to depth 6, has 224
six-rings.

Franzblau, D. S. (1991). Computation of ring statistics for network
models of solids. Physical Review B 44, 4925.
<https://doi.org/10.1103/PhysRevB.44.4925>

## Cages and shell symmetry

```r
cages(frame)
table(symmetry(frame))
signature_cages(frame, "512")
```

`cages()` returns one row per atom (`atom`, `cage`, `name`). The
attributes `n_ih`, `n_ic`, `n_both`, and `n_water` are disjoint and sum
to the number of atoms. On ice Ih they are 128 hexagonal, 0 cubic, 0
both, and 0 water. `cage` is 0 water, 1 hexagonal, 2 cubic, 3 both.
`graph = "seeded"` is the default. `"mutual"`, `"cutoff"`, and
`"knn-union"` are the other graphs.

`symmetry()` is an integer code per atom: 0 ice Ih, 1 ice Ic, 2
stacking-disordered, -1 otherwise.

`signature_cages()` counts closed cages of one ring census. `"512"` is
twelve pentagons. The return value is `c(n_cages, n_atoms)`.

## Steinhardt parameters

```r
tip <- read_frame(dseams_example("exampleTraj.lammpstrj"), type = 2L)
summary(steinhardt(tip, order_l = 3L)$ql)
head(q4_q6(frame))
```

`steinhardt()` returns `atom`, `ql`, and `qlbar` for one degree.
Degrees 3, 4, 6, 8, and 12 are computed. `qlbar` is the Lechner-Dellago
neighbour average. `q4_q6()` returns `q4`, `q6`, `q4bar`, and `q6bar`
on the cutoff shell. On the mixed frame the mean local q3 is 0.3749.

Steinhardt, P. J., Nelson, D. R. and Ronchetti, M. (1983).
Bond-orientational order in liquids and glasses. Physical Review B 28,
784. <https://doi.org/10.1103/PhysRevB.28.784>

## Two frames

```r
both <- read_frame(dseams_example("exampleTraj.lammpstrj"), type = -1L)
jump_tau90(both, both, dt = 1, oxygen_type = 2L, hydrogen_type = 1L)
```

`jump_tau90()` returns `dt` when any water's H-H vector rotates by at
least 90 degrees, and `NaN` otherwise. Both frames need oxygen and
hydrogen. Comparing a frame with itself returns `NaN`.

## A system handle

`seams_system_new()` returns an empty handle. `seams_system_read()`
loads one frame into it and returns the atom count. The path follows
the same rules as `read_frame()`: LAMMPS and XYZ on every build,
chemfiles formats when `dseams_features()` reports `chemfiles`, and
readcon `.con` files when it reports `readcon`. readcon-core also
defines `.convel`; this engine routes `.con`. Each later
`seams_*` function analyses that frame. R frees the handle when the
object is collected. A failed read stops with the engine's message and
leaves the previous frame in place.

```r
sys <- seams_system_new()
seams_system_read(sys, dseams_example("ice1h.lammpstrj"))
seams_chill(sys)
seams_cages(sys)
```

The complete low-level example
[`inst/examples/r_capi.R`](../../inst/examples/r_capi.R) calls every
`seams_*` wrapper and compares its result with the C++ reference executable.
`DSEAMS_ROOT` names the seams-core checkout and `SEAMS_CPP_ORACLE` names its
`build/bindings/binding_oracle`; the package and oracle must use the same
engine build.

`seams_chill()` returns the nine population counts in the label order
above. `graph = 0` is the cutoff list and `graph = 1` is the mutual
list. `rule = 0` is the published CHILL+ rule and `rule = 1` is the
OVITO variant. `seams_cages()` returns `n_hex`, `n_cubic`, `n_water`,
and `n_both`. The other `seams_*` functions are the same analyses one
handle at a time: neighbour lists, radial distribution, coordination,
hydrogen bonds, density, rings, prisms, monolayers, fingerprints, and
site tables. Each page in the reference shows the arguments and a
runnable example.

`dseams_threads()` reports the OpenMP thread count, and
`dseams_threads(n)` sets it for later calls from this R session.
`dseams_version()` is the engine version this package was built with.
`dseams_features()` reports the readers of the engine this build calls.

## Ownership

`dseams_frame` and `dseams_system` objects contain external pointers. R
releases their native memory when the owning object is collected. Keep the
frame or system object alive while calling its methods; do not extract and
retain `frame$ptr` on its own.

Neighbour, ring, cage, and fingerprint handles created inside a `seams_*`
call are released before that call returns. A `dseams_system` is different:
the caller creates it with `seams_system_new()`, may reuse it for several
analyses, and lets its finalizer release it.

## Errors

A missing path stops in `normalizePath` before the engine is called.
An empty handle stops with the engine's message. Either failure is an
ordinary R error, so `tryCatch()` sees it.
