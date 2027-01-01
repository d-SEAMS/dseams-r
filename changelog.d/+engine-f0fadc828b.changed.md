The source package bundles seams-core commit `f0fadc828b`, which follows release 2.20.4.
Geometry, fits, order parameters, densities, collective variables and SOAP spectra in that engine use rgsafemath, so a result can differ from that of an earlier release in the last digits.
The [notes for the next engine release](https://github.com/d-SEAMS/seams-core/tree/f0fadc828b17219ca02086bc0b378a023a89551f/changelog.d/2.20.5) list its corrections.
The package version moves to 2.20.4, the version of the engine.
The bundled build needs Rust 1.91.1 or newer, because LinkCell does.
The bundled reader is readcon-core 0.27.4.
