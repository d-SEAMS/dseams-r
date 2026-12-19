ice1h <- dseams_example("ice1h.lammpstrj")
tip <- dseams_example("exampleTraj.lammpstrj")
nuc <- dseams_example("nucleation_f1.lammpstrj")

test_that("ice Ih is 128 hexagonal waters and 256 six-rings", {
  frame <- read_frame(ice1h, type = -1L)
  expect_s3_class(frame, "dseams_frame")
  expect_identical(nframes(ice1h), 1L)
  expect_identical(dim(positions(frame)), c(128L, 3L))
  ice <- chill_plus(frame, graph = "cutoff")
  expect_identical(sum(ice$name == "hexagonal"), 128L)
  expect_identical(attr(ice, "counts")[[2]], 128L)
  rings <- primitive_rings(frame, graph = "cutoff", max_depth = 6L)
  expect_identical(rings$n[rings$size == 6L], 256L)
  q <- q4_q6(frame)
  expect_identical(nrow(q), 128L)
  expect_true(all(is.finite(q$q6)))
  expect_length(symmetry(frame), 128L)
  expect_true(is.nan(jump_tau90(frame, frame, dt = 1)))
})

test_that("CHILL+ on the mixed TIP4P frame matches the CLI", {
  frame <- read_frame(tip, type = 2L)
  expect_identical(nrow(positions(frame)), 250L)
  ice <- chill_plus(frame)
  expect_s3_class(ice, "data.frame")
  tab <- table(ice$name)
  expect_false("clathrate" %in% names(tab))
  expect_identical(as.integer(tab[["interClathrate"]]), 9L)
  expect_identical(as.integer(tab[["water"]]), 241L)
  expect_identical(ice$label, chill_plus(frame, graph = "cutoff")$label)
  mutual <- table(chill_plus(frame, graph = "mutual")$name)
  expect_identical(as.integer(mutual[["clathrate"]]), 1L)
  expect_identical(as.integer(mutual[["interClathrate"]]), 7L)
  expect_identical(as.integer(mutual[["water"]]), 242L)
  cages_df <- cages(frame)
  expect_identical(attr(cages_df, "n_water"), 250L)
  expect_identical(attr(cages_df, "n_ih"), 0L)
  rings <- primitive_rings(frame, max_depth = 8L)
  expect_identical(rings$n[rings$size == 6L], 224L)
  sig <- signature_cages(frame, "512")
  expect_true(all(sig >= 0L))
  expect_length(symmetry(frame), 250L)
  q3 <- steinhardt(frame, order_l = 3L)
  # The default graph is the cutoff shell (seams_frame_steinhardt).
  # 0.389362 is the mutual four-nearest mean and must not be this value.
  got <- mean(q3$ql[is.finite(q3$ql)])
  expect_equal(got, 0.374897, tolerance = 1e-4)
  expect_false(abs(got - 0.389362) < 1e-4)
})

test_that("CHILL+ under SEAMS_PRODUCT=ozaki-ii and SEAMS_SUM=repro matches default", {
  if (!any(file.exists(file.path(.libPaths(), "dseams", "Meta", "package.rds")))) {
    skip("dseams is not installed in .libPaths()")
  }
  fmt <- function(ice) {
    paste(
      paste(as.integer(attr(ice, "counts")), collapse = ","),
      paste(as.integer(ice$label), collapse = ","),
      sep = "|"
    )
  }
  ih_ref <- chill_plus(read_frame(ice1h, type = -1L), graph = "cutoff")
  tip_frame <- read_frame(tip, type = 2L)
  tip_ref <- chill_plus(tip_frame, graph = "cutoff")
  tip_mut_ref <- chill_plus(tip_frame, graph = "mutual")
  expected <- paste(fmt(ih_ref), fmt(tip_ref), fmt(tip_mut_ref), sep = ";")

  script <- tempfile(fileext = ".R")
  out <- tempfile()
  on.exit(unlink(c(script, out)), add = TRUE)
  writeLines(
    c(
      "suppressPackageStartupMessages(library(dseams))",
      "fmt <- function(ice) {",
      "  paste(",
      "    paste(as.integer(attr(ice, 'counts')), collapse = ','),",
      "    paste(as.integer(ice$label), collapse = ','),",
      "    sep = '|'",
      "  )",
      "}",
      "ih <- chill_plus(read_frame(dseams_example('ice1h.lammpstrj'), type = -1L), graph = 'cutoff')",
      "tf <- read_frame(dseams_example('exampleTraj.lammpstrj'), type = 2L)",
      "tc <- chill_plus(tf, graph = 'cutoff')",
      "tm <- chill_plus(tf, graph = 'mutual')",
      "cat('OZAKI_REPRO:', paste(fmt(ih), fmt(tc), fmt(tm), sep = ';'), '\\n', sep = '')"
    ),
    script
  )

  # On Windows, system2(env=) is pasted onto the command line and is
  # not the process environment. The child inherits the variables set here.
  libs <- paste(.libPaths(), collapse = .Platform$path.sep)
  vars <- c("R_LIBS", "R_LIBS_USER", "SEAMS_PRODUCT", "SEAMS_SUM")
  old <- Sys.getenv(vars, unset = NA_character_)
  Sys.setenv(
    R_LIBS = libs,
    R_LIBS_USER = libs,
    SEAMS_PRODUCT = "ozaki-ii",
    SEAMS_SUM = "repro"
  )
  on.exit({
    missing <- is.na(old)
    if (any(!missing)) {
      do.call(Sys.setenv, as.list(old[!missing]))
    }
    if (any(missing)) {
      Sys.unsetenv(vars[missing])
    }
  }, add = TRUE)

  rscript <- file.path(
    R.home("bin"),
    if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript"
  )
  args <- c("--vanilla", shQuote(script))
  status <- system2(rscript, args, stdout = out, stderr = out)
  lines <- if (file.exists(out)) readLines(out, warn = FALSE) else character()
  log <- paste(lines, collapse = "\n")
  if (!identical(status, 0L)) {
    cat(
      sprintf(
        "child status %s\ncommand: %s %s\n%s\n",
        status,
        rscript,
        paste(args, collapse = " "),
        if (nzchar(log)) log else "(no stdout or stderr)"
      ),
      file = stderr()
    )
  }
  expect_identical(status, 0L)
  hit <- grep("^OZAKI_REPRO:", lines, value = TRUE)
  expect_length(hit, 1L)
  expect_identical(sub("^OZAKI_REPRO:", "", hit[[1L]]), expected)

  for (product in c("dot2", "repro")) {
    reduction <- if (product == "dot2") "neumaier" else "repro"
    Sys.setenv(SEAMS_PRODUCT = product, SEAMS_SUM = reduction)
    result <- system2(rscript, args, stdout = TRUE, stderr = TRUE)
    expect_null(attr(result, "status"), info = paste(result, collapse = "\n"))
    line <- grep("^OZAKI_REPRO:", result, value = TRUE)
    expect_length(line, 1L)
    expect_identical(sub("^OZAKI_REPRO:", "", line[[1L]]), expected, info = product)
  }
})

test_that("seeded cages under SEAMS_OFFLOAD match the host", {
  frame <- read_frame(nuc, type = 1L)
  saved_offload <- Sys.getenv("SEAMS_OFFLOAD", unset = NA)
  on.exit(if (is.na(saved_offload)) Sys.unsetenv("SEAMS_OFFLOAD") else
    Sys.setenv(SEAMS_OFFLOAD = saved_offload), add = TRUE)
  Sys.unsetenv("SEAMS_OFFLOAD")
  host <- cages(frame, graph = "seeded")
  Sys.setenv(SEAMS_OFFLOAD = "1")
  off <- cages(frame, graph = "seeded")
  Sys.unsetenv("SEAMS_OFFLOAD")
  expect_identical(off$cage, host$cage)
  for (key in c("n_ih", "n_ic", "n_both", "n_water")) {
    expect_identical(attr(off, key), attr(host, key))
  }
  n <- attr(host, "n_ih") + attr(host, "n_ic") + attr(host, "n_both") +
    attr(host, "n_water")
  expect_identical(n, nrow(host))
  expect_gt(attr(host, "n_both"), 0L)
})

test_that("seeded cages match the seams CLI", {
  # SEAMS_BIN is a seams CLI from the same engine version. The bundled
  # R CMD check does not build that binary; the linked job does.
  bin <- Sys.getenv("SEAMS_BIN", unset = "")
  if (bin == "" || !file.exists(bin)) {
    skip("SEAMS_BIN is not set")
  }
  frame <- read_frame(nuc, type = 1L)
  host <- cages(frame, graph = "seeded")
  line <- system2(bin, c("cages", nuc, "--graph", "seeded", "--cutoff", "3.5"),
                  stdout = TRUE)
  parts <- strsplit(line[[length(line)]], " +")[[1]]
  # nop N graph seeded hexagonal H cubic C both B water W
  expect_identical(as.integer(parts[[6]]), attr(host, "n_ih"))
  expect_identical(as.integer(parts[[8]]), attr(host, "n_ic"))
  expect_identical(as.integer(parts[[10]]), attr(host, "n_both"))
  expect_identical(as.integer(parts[[12]]), attr(host, "n_water"))
})

test_that("cubic ice is 4096 cubic and 4096 double-diamond", {
  # mW_cubic.lammpstrj (1.4 MB) is not shipped. seams_input() uses a
  # local copy or fetches the one pinned by seams-core v2.15.0, and checks
  # its SHA-256; it skips only with no local copy and no network.
  cubic <- seams_input("mW_cubic.lammpstrj")
  frame <- read_frame(cubic, type = 1L)
  ice <- chill_plus(frame)
  expect_identical(sum(ice$name == "cubic"), 4096L)
  found <- cages(frame)
  expect_identical(attr(found, "n_ic"), 4096L)
  expect_gte(nframes(cubic), 1L)
  expect_output(print(frame), "dseams frame")
  order <- q4_q6(frame)
  expect_identical(nrow(order), 4096L)
  tau <- jump_tau90(frame, frame, dt = 1)
  expect_true(is.na(tau) || is.finite(tau))
  expect_identical(
    nrow(steinhardt(frame, order_l = 6L, graph = "cutoff")),
    4096L
  )
})
