# rOpenSci software-review submission (draft)

Draft for Rohit Goswami to review. This file is the issue body, shaped
by the current "Submit software for review" issue form at
<https://github.com/ropensci/software-review/blob/main/.github/ISSUE_TEMPLATE/A-submit-software-for-review.md>
(the 16 HTML-comment markers below, such as `author1` and `repourl`,
match that form field for field; an older single-file
`.github/ISSUE_TEMPLATE.md` link some drafts of this kind cite no longer
resolves). It has not been opened on
<https://github.com/ropensci/software-review>. Confirm the author
attestations and the coauthor GitHub handles before pasting it into a new
issue.

The package is the root of <https://github.com/d-SEAMS/dseams-r>. The srr
assessment is `srr-standards.md`.

After acceptance, rOpenSci can co-submit a short paper to the Journal of
Open Source Software. No such paper is in the repository yet; write one
before asking for the co-submission in the review thread. It is separate
from the R package archive (CRAN) upload and from this issue.

---

<!---
Below, please enter values for (1) submitting author GitHub handle (replacing "@github_handle@); and (2) Repository URL (replacing "https://repourl"). Values for additional package authors may also be specified, replacing "@github_handle1", "@github_handle2" - delete these if not needed. DO NOT DELETE HTML SYMBOLS (everything between "<!" and ">"). Replace only "@github_handle" and "https://repourl". This comment may be deleted once it has been read and understood.
--->

- Submitting Author Name: Rohit Goswami
- Submitting Author Github Handle: <!--author1-->@HaoZeke<!--end-author1-->
- Other Package Authors Github handles: (comma separated, delete if none) <!--author-others-->@amritagos, @RuhiRG<!--end-author-others-->
- Repository: <!--repourl-->https://github.com/d-SEAMS/dseams-r<!--end-repourl-->
- Version submitted: 2.15.0
- Submission type: <!--submission-type-->Standard<!--end-submission-type-->
- Editor: <!--editor--> TBD <!--end-editor-->
- Reviewers: <!--reviewers-list--> TBD <!--end-reviewers-list-->
- <!--due-dates-list--><!--end-due-dates-list-->
- Archive: TBD
- Version accepted: TBD
- Language: <!--language-->en<!--end-language-->

---

-   Paste the full DESCRIPTION file inside a code block below:

```
Package: dseams
Type: Package
Title: Ice Classification and Ring Statistics for Molecular Simulations
Version: 2.20.4
Date: 2026-12-24
Authors@R: c(
    person("Rohit", "Goswami", email = "rgoswami@ieee.org",
           role = c("aut", "cre", "cph"),
           comment = c(ORCID = "0000-0002-2393-8056")),
    person("Amrita", "Goswami", role = "aut",
           comment = c(ORCID = "0000-0001-8706-2383")),
    person("Ruhila", "Goswami", role = "ctb",
           comment = c(ORCID = "0000-0002-5443-9356")),
    person("rgdesc developers", role = "cph",
           comment = "rgsafemath crates and headers in src/readcon-core"),
    person("d-SEAMS core team", role = "cph",
           comment = "seams-core engine sources bundled in src/seams"),
    person("The Board of Trustees of the University of Illinois", role = "cph",
           comment = "VMD molfile plugins bundled with chemfiles"),
    person("Rob", "Lahaye", role = c("ctb", "cph"),
           comment = "abinitplugin.c in the bundled VMD molfile plugins"),
    person("Greg", "Turk", role = "ctb",
           comment = "ply.c and ply.h in the bundled VMD molfile plugins"),
    person("Georgia Institute of Technology", role = "cph",
           comment = "ply.c and ply.h in the bundled VMD molfile plugins"),
    person("D. E. Shaw Research, LLC", role = "cph",
           comment = "dms, dtr and maeff plugins in the bundled VMD molfile plugins"),
    person("The Regents of the University of California", role = "cph",
           comment = "ReadPARM.h and ReadPARM7.h in the bundled VMD molfile plugins"),
    person("Axel", "Kohlmeyer", role = c("ctb", "cph"),
           comment = "hoomdplugin.c in the bundled VMD molfile plugins"),
    person("Henri", "Menke", role = "ctb",
           comment = "vtfplugin.c in the bundled VMD molfile plugins"),
    person("Olaf", "Lenz", role = "ctb",
           comment = "vtfplugin.c in the bundled VMD molfile plugins"),
    person("Miha", "Gunde", role = c("ctb", "cph"),
           comment = "iralib_interf.h (IRA/SOFI C API) in src/seams"),
    person("Aladdin Enterprises", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Alexander", "Huszagh", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Andrzej", "Krzemienski", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Arm Limited", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Arseny", "Kapoulkine", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("CNRI", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Chad", "Austin", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Charly", "Chevalier", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Colin", "Hirsch", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Continuum Analytics, Inc.", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Dan", "Burkert", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Daniel", "Frey", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("David", "Renshaw", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("David", "van der Spoel", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("DutchGhost", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Edward", "Diener", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Enthought, Inc.", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Erik", "Lindahl", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("FURUHASHI", "Sadayuki", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Franz", "Detro", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Global Phasing Ltd.", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Google Inc.", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Guillaume", "Fraux", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Jean-loup", "Gailly", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Jessica", "Hamilton", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Joel", "Falcou", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Julian", "Seward", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("KONDO", "Takatoshi", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Kitware, Inc.", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Kristen", "Wegner", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("MIZUKI", "Hirata", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Mark", "Adler", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Martin", "Moene", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Massachusetts Institute of Technology", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Matteo", "Frigo", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Max-Planck-Society", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Microsoft Corporation", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Nicholas", "Allegra", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Paul", "Dreik", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Paul", "Mensonides", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Peter", "Bell", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Remotion (Igor Schulz)", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Rene", "Rivera", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Sandstorm Development Group, Inc.", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("SciPy Developers", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Sean", "Barrett", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Sphinx team, see AUTHORS", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Stichting Mathematisch Centrum Amsterdam", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("The GROMACS development team", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("The Rust Project Developers", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Theochem @ Haskoli Islands", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Toru", "Niina", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Twitter, Inc.", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Ulf", "Adams", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Ulrik", "Sverdrup", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Victor", "Zverovich", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Vladimir", "Keleshev", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Vladimir", "Volodko", role = "cph",
           comment = "copyright holder named by the vendored sources"),
    person("Yevhenii", "Reizner", role = "cph",
           comment = "copyright holder named by the vendored sources")
    )
Description: Structural analysis of water and ice in molecular dynamics
    trajectories, using the 'd-SEAMS' engine (Goswami, Goswami and Singh
    (2020) <doi:10.1021/acs.jcim.0c00031>). Reads 'LAMMPS' dumps, 'XYZ'
    files, 'CON' files, and the trajectory formats from 'chemfiles',
    and returns data frames of 'CHILL+' ice labels
    (Nguyen and Molinero (2015) <doi:10.1021/jp510289t>), primitive
    ring counts (Franzblau (1991) <doi:10.1103/PhysRevB.44.4925>),
    hexagonal and double-diamond cages, and Steinhardt bond-orientational
    order parameters (Steinhardt, Nelson and Ronchetti (1983)
    <doi:10.1103/PhysRevB.28.784>). The engine is compiled from bundled
    C++ sources.
License: MIT + file LICENSE
License_restricts_use: yes
Copyright: See file inst/COPYRIGHTS for the copyright holders in
    Authors@R, and inst/AUTHORS for the copyright holders of the
    bundled engine, readcon-core, Rust crates, the Rust standard library
    and compiler-rt rustc links into that library, chemfiles, and the
    libraries chemfiles bundles, including the VMD molfile plugins and
    their ABINIT (Rob Lahaye), PLY (Greg Turk, Georgia Institute of
    Technology) and VTF (Olaf Lenz and Henri Menke) sources, the BSD
    tngplugin.cxx, and the Apache-2.0 iralib_interf.h (Miha Gunde) in
    the engine. LICENSE.note gives their licences and quotes the ABINIT,
    PLY and TNG terms. The MIT grant in file LICENSE does not remove
    those restrictions: abinitplugin.c may not be part of a closed-source
    project, and ply.c and ply.h may not be sold.
URL: https://r.dseams.info/, https://docs.dseams.info,
    https://github.com/d-SEAMS/dseams-r,
    https://github.com/d-SEAMS/seams-core
BugReports: https://github.com/d-SEAMS/dseams-r/issues
Encoding: UTF-8
Depends:
    R (>= 4.2.0)
Suggests:
    covr,
    knitr,
    rmarkdown,
    testthat (>= 3.0.0)
LinkingTo:
    cpp11 (>= 0.4.0),
    RcppEigen (>= 0.3.4.0.0)
VignetteBuilder: knitr
SystemRequirements: C++20, GNU make, Cargo (Rust's package manager),
    rustc (>= 1.91.1; on Windows with the x86_64-pc-windows-gnu target, or
    aarch64-pc-windows-gnullvm on ARM64), cmake (>= 3.15), objcopy (GNU
    binutils or LLVM), SQLite3 (library and headers)
NeedsCompilation: yes
Config/testthat/edition: 3
X-schema.org-keywords: molecular-dynamics, trajectory-analysis, ice,
    clathrate-hydrates, ring-statistics, d-seams
Roxygen: list(markdown = TRUE)
Config/roxygen2/version: 8.1.1
```

The R package is the root of that repository. Amrita Goswami is an
author (`aut`) and Ruhila Goswami a contributor (`ctb`) in the DESCRIPTION.

## Scope

- Please indicate which category or categories from our [package fit policies](https://devguide.ropensci.org/softwarereview_policies.html#package-categories) this package falls under: (Please check an appropriate box below. If you are unsure, we suggest you make a pre-submission inquiry.):

	- [ ] data retrieval
	- [ ] data extraction
	- [x] data munging
	- [ ] data deposition
    - [ ] data validation and testing
	- [ ] workflow automation
	- [ ] version control
	- [ ] citation management and bibliometrics
	- [ ] scientific software wrappers
	- [ ] field and lab reproducibility tools
	- [ ] database software bindings
	- [ ] geospatial data
	- [ ] translation
    - [ ] rOpenSci internal tools

- Explain how and why the package falls under these categories (briefly, 1-2 sentences):

  `dseams` compiles the d-SEAMS C++ engine directly into the R package
  (`LinkingTo: cpp11, RcppEigen`) rather than calling an external program
  at run time. The [package fit
  policies](https://devguide.ropensci.org/softwarereview_policies.html#package-categories)
  restrict "scientific software wrappers" to packages wrapping "non-R
  utility programs" and exclude bundled C/C++ libraries. `data munging`
  matches the package's I/O surface: [the
  guide](https://devguide.ropensci.org/softwarereview_policies.html#package-categories)
  describes that category as tools "for handling data in specific
  scientific formats generated from scientific workflows". `read_frame()`
  (`R/dseams.R:50-62`) parses LAMMPS dump and Cartesian coordinate (XYZ)
  trajectories from a molecular-dynamics workflow into an R-native
  `dseams_frame`. The package also goes beyond plain reformatting.
  `chill_plus()` (`R/dseams.R:144-156`) assigns each atom one of nine
  `CHILL+` labels (Nguyen and Molinero's ice-classification algorithm)
  from a computed q3 order parameter. `cages()` (`R/dseams.R:176-187`)
  and `primitive_rings()` (`R/dseams.R:209-222`) build a neighbour graph
  from the coordinates and classify or count ring and cage membership.
  `symmetry()` (`R/dseams.R:286-294`) assigns a shell-symmetry code from
  a root-mean-square deviation (RMSD) to a reference ice template.
  `steinhardt()` (`R/dseams.R:321-336`) and `q4_q6()` (`R/dseams.R:354-364`)
  are closest to a plain reformat, computing bond-orientational order
  parameters per atom and returning data frames. See the
  presubmission-inquiry note below.

- Who is the target audience and what are scientific applications of this package?

  This package serves researchers who analyse molecular-dynamics
  trajectories of water, ice, and clathrate hydrates alongside other R
  packages. Its functions label hexagonal and cubic ice and count rings
  and cages. They also report hydrogen-bond, density, coordination, and
  order-parameter summaries for a frame read from LAMMPS, XYZ,
  chemfiles, or readcon inputs.

- Are there other R packages that accomplish the same thing? If so, how does yours differ or meet [our criteria for best-in-category](https://ropensci.github.io/dev_guide/policies.html#overlap)?

  We checked the live CRAN package index
  (<https://CRAN.R-project.org/web/packages/available_packages_by_name.html>;
  the command, date, and title hits are in `docs/cran-search.log`) for
  "chill", "clathrate", "hydrate", "molecular dynamics", and "franzblau".
  No CRAN package performs `CHILL+` ice classification, Franzblau
  primitive rings, or a clathrate/cage census. The only genuine "chill"
  hits are agricultural chill-hour models (`ChillModels`, `chillR`), an
  unrelated domain (a substring search on "chill" also matches `Achilles`,
  a clinical data-source package). "molecular dynamics" matches two
  packages: `SOMMD` performs self-organising-map analysis of simulation
  output rather than structure classification, and `xvm` reads and plots
  GROMACS scalar time series (`.xvg`/`.xpm` files: RMSD, energy,
  temperature) rather than LAMMPS dumps or XYZ trajectories, without
  computing `CHILL+` labels, primitive rings, cages, or shell symmetry.
  Neither package covers what `dseams` computes. Outside CRAN,
  [`OVITO`](https://www.ovito.org/) (Open Visualisation Tool) is standalone
  visualisation and analysis software for particle-based simulations that
  identifies some of the same structures, rather than an R package or the
  d-SEAMS engine itself. `dseams` is the R binding of the d-SEAMS C++
  engine. On `ice1h.lammpstrj` (every atom), `R/dseams.R:120-121`
  documents and `tests/testthat/test-ice.R:10-11` asserts the published
  `CHILL+` reference count of 128 hexagonal waters. That value matches
  the count recorded in the engine's Python and Julia binding docs for
  the same input
  ([`docs/api/python.md`](https://github.com/d-SEAMS/seams-core/blob/main/docs/api/python.md):
  "the same call returns 128 at index 1";
  [`docs/api/julia.md`](https://github.com/d-SEAMS/seams-core/blob/main/docs/api/julia.md):
  128 hexagonal waters at 3.5 A), both in `d-SEAMS/seams-core`. The 256
  primitive-ring count on that file is this package's own tested value
  (`R/dseams.R:121`, `tests/testthat/test-ice.R:14`), unverified against
  the Python or Julia docs.

- (If applicable) Does your package comply with our [guidance around _Ethics, Data Privacy and Human Subjects Research_](https://devguide.ropensci.org/policies.html#ethics-data-privacy-and-human-subjects-research)?

  Not applicable. The package reads molecular-simulation trajectories and
  processes physical coordinate data only, with no human-subject data.

- If you made a pre-submission inquiry, please paste the link to the corresponding issue, forum post, or other discussion, or `@tag` the editor you contacted.

  No pre-submission inquiry yet; see the recommendation and draft text
  below.

- Explain reasons for any [`pkgcheck` items](https://docs.ropensci.org/pkgcheck/) which your package is unable to pass.

  This revision omits a `pkgcheck` run and records `R CMD check --as-cran`
  and `testthat` summaries from this tree instead. Statistical-software
  standards are assessed in `srr-standards.md`. Because `dseams` is
  structural-analysis software rather than statistical software, the
  statistical category standards (Bayesian, regression, machine learning,
  distributions, exploratory data analysis, spatial, time series,
  unsupervised learning) remain inapplicable and `@srrstats` tags are
  omitted.

  Two exported names that other packages also use are kept:

  - Function names duplicated in other packages: `positions()` is also
    exported by `mixvlmc`, `splus2R`, and `splusTimeSeries`, and
    `symmetry()` by `DecomposeR` and `xnet`. Both names stay because they
    are the plain English names for what they return here (the atom
    coordinate matrix of a frame, and its shell-symmetry code). `dseams`
    stays independent of those packages, avoids re-exporting them, and has
    no collision inside its own namespace.

### Presubmission inquiry

None of the listed categories is an exact match: `data munging` is the
closest fit (see above), while `chill_plus()`, `cages()`,
`primitive_rings()`, and `symmetry()` classify structures (`CHILL+` ice
labels, ring and cage membership, and shell symmetry) computed from a
neighbour graph rather than only reformatting values already present in
the input file. A pre-submission inquiry to confirm scope before opening
the full review issue is therefore the right next step, rather than
asserting a category that may fail editor triage. The draft inquiry
follows for Rohit to review, edit, and post himself; it remains unsent.

> **Draft presubmission inquiry (not yet posted)**
>
> Title: Presubmission inquiry: dseams, an R interface to the d-SEAMS
> ice/water structural-analysis engine
>
> `dseams` (<https://github.com/d-SEAMS/dseams-r>) reads LAMMPS dump and
> XYZ molecular-dynamics trajectories and returns R data frames of
> `CHILL+` ice labels, Franzblau primitive ring counts, hexagonal and
> double-diamond cage membership, and Steinhardt bond-orientational order
> parameters, computed by the bundled d-SEAMS C++ engine (compiled into
> the package rather than called as an external program). I am unsure
> which package-fit category this falls under. `scientific software
> wrappers` is excluded by its own definition, since the engine is a C++
> library linked into the package rather than a wrapped external utility.
> `data munging` looks closest, since the package parses a scientific file
> format produced by a simulation workflow into structured, documented
> data frames, though four of its functions classify structures rather
> than only reformatting them. Does `dseams` fit the Software Peer Review
> scope, and if so under which category?

## Technical checks

Confirm each of the following by checking the box.

- [x] I have read the [rOpenSci packaging guide](https://devguide.ropensci.org/building.html).
- [x] I have read the [author guide](https://devguide.ropensci.org/softwarereview_author.html) and I expect to maintain this package for at least 2 years or to find a replacement.

This package:

- [x] complies with the Terms of Service of every service it interacts with.
- [x] carries a CRAN and Open Source Initiative (OSI) accepted licence.
- [x] contains a [README with instructions for installing the development version](https://ropensci.github.io/dev_guide/building.html#readme).
- [x] includes [documentation with examples for all functions, created with roxygen2](https://ropensci.github.io/dev_guide/building.html#documentation).
- [x] contains a vignette with examples of its essential functions and uses.
- [x] has a [test suite](https://ropensci.github.io/dev_guide/building.html#testing).
- [x] has [continuous integration](https://ropensci.github.io/dev_guide/ci.html), including reporting of test coverage.

## Generative AI use

- [x] Generative AI tools were used to produce some of the material in this submission.

Generative AI tools were used while drafting and revising parts of this repository, including portions of the documentation and this submission issue. I have reviewed all AI-assisted contributions, including the parts of this file, and take full responsibility for the correctness of the code and the accuracy of the statements made here.

## Publication options

- [x] Do you plan for this package to go on CRAN?
- [ ] Do you plan for this package to go on Bioconductor?

- [ ] Do you wish to submit an Applications Article about your package to [Methods in Ecology and Evolution (MEE)](http://besjournals.onlinelibrary.wiley.com/hub/journal/10.1111/(ISSN)2041-210X/)? If so:

<details>
<summary>MEE options</summary>

- [ ] The package is novel and will be of interest to the broad readership of the journal.
- [ ] The manuscript describing the package is no longer than 3000 words.
- [ ] You plan to archive the code for the package in a long-term repository that meets the requirements of the journal (see [MEE's Policy on Publishing Code](https://besjournals.onlinelibrary.wiley.com/hub/journal/2041210x/policyonpublishingcode.html)).
- (*Scope: Do consider MEE's [Aims and Scope](http://besjournals.onlinelibrary.wiley.com/hub/journal/10.1111/(ISSN)2041-210X/aims-and-scope/read-full-aims-and-scope.html) for your manuscript. We make no guarantee that your manuscript will be within MEE scope.*)
- (*Although optional, we strongly recommend having a full manuscript prepared when you submit here.*)
- (*Please submit your package to Methods in Ecology and Evolution through rOpenSci rather than separately.*)

</details>

After software review, rOpenSci can co-submit an accepted package to the
Journal of Open Source Software. That option requires a companion paper,
which remains unwritten in this repository and unchecked in the boxes
above.

## Code of conduct

- [x] I agree to follow [rOpenSci's Code of Conduct](https://ropensci.org/code-of-conduct/) during review and while maintaining the package after acceptance.

## Package checks (`pkgcheck`)

Continuous integration lives in `.github/workflows/`.
The run history is on the Actions page:
<https://github.com/d-SEAMS/dseams-r/actions>.

- `r-cmd-check.yml` (`name: R-CMD-check`) runs on pushes and pull
  requests to `main`, `develop`, and `release/**`, and on
  `workflow_dispatch`. The bundled job copies the engine at the pin in
  `tools/seams-core.ref` and runs `R CMD check --no-manual --as-cran`
  on Linux (R release and devel), macOS, and Windows. Linux installs
  binutils and qpdf. The macOS job installs no LLVM: the bundled readers
  are rewritten with the `rust-objcopy` of the Rust toolchain, and a step
  checks that. Linux and macOS run `tools/check-reader-symbols.sh`
  and fail if objcopy, nm, ar, or the C compiler is missing. On the
  Linux release cell that job also checks that `cpp11::cpp_register()`
  leaves `R/cpp11.R` and `src/cpp11.cpp` unchanged. The linked job
  builds seams-core at that pin with `-Dwith_chemfiles=enabled
  -Dwith_readcon=enabled`, so the linked engine has the chemfiles Visual
  Molecular Dynamics (VMD) molfile readers and the `.con` readers the
  bundled copy has, runs `tools/check-reader-symbols.sh`, and runs
  `R CMD check --no-manual` with the package linked against that build.
  Both jobs set `_R_CHECK_FORCE_SUGGESTS_=true` and
  `DSEAMS_REQUIRE_DATA=1`, and after the check run
  `tools/check-test-inputs.R`, which fails unless the cubic-ice test read
  `mW_cubic.lammpstrj` with its pinned SHA-256 without skipping. The
  bundled Linux and macOS jobs install qpdf.
- `r-universe.yml` (`name: R-universe`) runs on pushes to `develop` and
  `ci/**`, and on `workflow_dispatch`. It calls the build workflow of
  <https://r-universe.dev> for Windows on x86-64 and ARM64 and for
  WebAssembly, then loads the WebAssembly package in webR and runs the
  tests that start no process.
- `test-coverage.yml` (`name: test-coverage`) runs on pushes and pull
  requests to `main` and `release/**`, and on `workflow_dispatch`.
  This job links the package to a seams-core build at the pin and runs
  covr on the R code (`.github/coverage.R`). `.covrignore` excludes
  `src` and `.pixi`, keeping the engine copy and C/C++ glue under `src/`
  outside that figure.   The workflow writes the per-file table to the job
  summary and saves the coverage object as an artefact rather than
  uploading to an external coverage service.
- `pkgdown.yml` (`name: pkgdown`) runs on pushes and pull requests to
  `main`, and on `workflow_dispatch`. This workflow generates the pkgdown
  site, checks the site and README links, and on a push to `main`
  publishes the site to GitHub Pages (<https://r.dseams.info/>). A later
  job checks the links on the published pages.
- `release.yml` (`name: Release`) runs on a `v*` tag. It checks that
  the tag names the `Version` field in DESCRIPTION and that
  `tools/seams-core.ref` pins `d-SEAMS/seams-core` at that tag, runs
  `R CMD check --as-cran --no-manual`, and publishes the source
  tarball for `d-SEAMS/dseams-r`.

`molfiles/src/ply.c` and `molfiles/src/ply.h` (Georgia Institute of
Technology, 1998) permit use, copying, modification, and distribution
on condition that the software is not sold. Both files are bundled
without being compiled. `molfiles/src/plyplugin.cxx` includes `ply.c`,
so that condition would apply if plyplugin were compiled. plyplugin is
excluded from the compiled list. `LICENSE.note` states this. DESCRIPTION
keeps `License: MIT + file LICENSE` and sets `License_restricts_use: yes`.
File `LICENSE` names those restricted components. `Authors@R` credits
Olaf Lenz for `vtfplugin.c` as well as Henri Menke.

`pkgcheck` was not run for this revision.

`R CMD check --as-cran --no-manual` ran on Ubuntu 24.04.5 long-term
support (LTS) with pixi R 4.5.3 (conda-forge, compiled by gcc 14.4.0),
with qpdf 11.9.0 and checkbashisms on `PATH`. The CRAN incoming checks
were on. `_R_CHECK_FORCE_SUGGESTS_=true` and
`_R_CHECK_COMPILATION_FLAGS_KNOWN_=-march=nocona` were set (the latter
names the conda-forge toolchain flag). `DSEAMS_ROOT` was a seams-core
v2.15.0 tree and `DSEAMS_REQUIRE_DATA=1`. `SEAMS_LIBDIR` was unset, so
the check compiled the bundled engine. The install printed
`rustc 1.100.1 (20ddd0171 2026-11-25)`,
`cargo 1.100.1 (3acc79c0c 2026-11-05)` and cmake 3.28.3. R prints curly
quotes, written below as American Standard Code for Information
Interchange (ASCII) apostrophes.

The bundled check, which compiles the engine copy as CRAN does, finished:

```
Status: 1 NOTE
```

0 errors | 0 warnings | 1 note

```
* checking CRAN incoming feasibility ... NOTE
Maintainer: 'Rohit Goswami <rgoswami@ieee.org>'

New submission

Size of tarball: 9583382 bytes
```

Where each note comes from:

- New submission and the size of the tarball: the package. The tarball
  carries the engine, readcon-core with its vendored crates, and
  chemfiles with every compiled reader and format, so installing needs
  no network. No reader, format, or licence file is left out to make it
  smaller. Rebuilds of the same tree on the same toolchain may differ
  by a few kilobytes, so the size is not fixed.

Installed size was `INFO` (15.1 MB, libs 14.4 MB) from this toolchain
(R 4.5.3, rustc 1.100.1, Ubuntu 24.04.5 LTS). Future file timestamps
were OK and the compilation-flags check was OK.

Without qpdf on `PATH` the same R also reports
`'qpdf' is needed for checks on size reduction of PDFs` as a WARNING;
that warning reflects the host environment.

A linked check against a seams-core v2.15.0 build (`SEAMS_LIBDIR`) was
not re-run for this revision.

The testthat run inside the bundled check printed:

```
[ FAIL 0 | WARN 0 | SKIP 2 | PASS 917 ]
```

The two skips are `SEAMS_BIN is not set` (`test-ice.R` line 77) and
`SEAMS_CPP_ORACLE is not set` (`test-doc-examples.R` line 99): those
tests compare against the seams-core executable and the C++ oracle of
the linked build, whereas a bundled build links none.

This bundled tree also lists `codemeta.json` in `.Rbuildignore`, so the
built source has no top-level copy and a check of this tree stays free of
that NOTE. The install test parses `tests/testthat/codemeta.json`.

In the Ubuntu bundled check, the cubic-ice test read `mW_cubic.lammpstrj`
with SHA-256
`66d854880bb9431abc9eb25d68b0622d94a0160dd03e1ac7d636343d9830485d`.
That 1.4 MB file stays outside the package. With no copy in
`$DSEAMS_ROOT/input/traj` or `DSEAMS_INPUT_CACHE` and no
`$DSEAMS_ROOT/input/fetch.py`, the test downloads the pinned copy, and
on CRAN it skips instead with:

```
Reason: mW_cubic.lammpstrj is not in DSEAMS_ROOT/input/traj or DSEAMS_INPUT_CACHE and network tests do not run on CRAN
```

Run against the installed package in a network namespace with no
network, the test skipped with that reason when `NOT_CRAN` was unset,
skipped with `... and huggingface.co is not reachable` when
`NOT_CRAN=true`, and failed with `cannot open URL` when
`DSEAMS_REQUIRE_DATA=1`.

`R CMD check` runs `test_check("dseams")` from `tests/testthat.R`
inside the unpacked source, where `00_pkg_src` still has
`tools/check-submission.R` and `tools/reader-symbols.sh`, so that run
exercises both the submission test and the symbol-map tests. `docs/` and
`codemeta.json` are listed in `.Rbuildignore` and stay out of
`00_pkg_src`. The install test parses `tests/testthat/codemeta.json`
with base R and compares its version, licence, and authors with
DESCRIPTION.

Exported names shared with other packages also stay in the same install
surface. `positions()` returns the frame coordinate matrix and
`symmetry()` returns the shell-symmetry code. `dseams` stays independent
of the other packages exporting those names, and neither name collides
inside this package.

`tests/testthat/test-ice.R` compares a mean Steinhardt q3 to 0.374897
with `expect_equal(..., tolerance = 1e-4)`. `tests/testthat/test-s3.R`
compares two means with `expect_equal(..., tolerance = 0)`.

`srr-standards.md` is the srr assessment. Because the package is
structural-analysis software rather than statistical software, `@srrstats`
tags are omitted.
