The package builds on Windows on ARM64. LLVM's objcopy stopped at the import
members that rustc puts in the reader archive there. The archive refers to
none of the symbols the build renames, so `tools/reader-symbols.sh` leaves it
as it is.
