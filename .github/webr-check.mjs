// webr-check.mjs LIBRARY TESTS: load the WebAssembly build of dseams from the
// R library LIBRARY in webR, and run the tests in TESTS that start no
// process. The builder of r-universe.dev installs that build without loading
// it, so nothing else runs it.
import { resolve } from "node:path";
import { WebR } from "webr";

const [library, tests] = process.argv.slice(2);

const webR = new WebR({ interactive: false });
try {
  await webR.init();
  for (const [root, target] of [[library, "/library"], [tests, "/tests"]]) {
    await webR.FS.mkdir(target);
    await webR.FS.mount("NODEFS", { root: resolve(root) }, target);
  }
  await webR.installPackages(["testthat"], { quiet: true });
  await webR.evalRVoid(`
    .libPaths(c("/library", .libPaths()))
    library(testthat)
    library(dseams)
    message(R.version.string, ", ", R.version$platform)
    files <- c(
      "api", "capi", "capi-bounds", "capi-reg", "hbond-lifetime", "io",
      "readers", "s3", "voronoi"
    )
    test_dir(
      "/tests",
      filter = sprintf("^(%s)$", paste(files, collapse = "|")),
      package = "dseams",
      load_package = "installed",
      stop_on_failure = TRUE
    )
    # The other tests of this file compare with an R process of their own.
    for (name in c(
      "ice Ih is 128 hexagonal waters and 256 six-rings",
      "CHILL+ on the mixed TIP4P frame matches the CLI"
    )) {
      test_file(
        "/tests/test-ice.R",
        desc = name,
        package = "dseams",
        load_package = "installed",
        stop_on_failure = TRUE
      )
    }
  `);
} catch (error) {
  console.error(error);
  process.exitCode = 1;
} finally {
  webR.close();
}
