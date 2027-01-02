The shared library keeps its debug symbols, as CRAN asks. `R CMD INSTALL --strip` removes them, which makes the installed package much smaller.
