#!/bin/sh
# Copyright (c) d-SEAMS developers
# Check the ELF dependency and the actual reader call in the linked R DSO.
set -eu
library=${1:?usage: check-linked-readcon.sh path/to/dseams.so}
symbols=$(nm -u "$library")
dependencies=$(readelf -d "$library")
if ! printf '%s\n' "$symbols" | grep -Eq '[[:space:]]rkr_count_frames(@.*)?$'; then
  printf '%s\n' 'linked dseams must call the readcon frame counter directly' >&2
  exit 1
fi
if ! printf '%s\n' "$dependencies" | grep -Eq 'NEEDED.*\[libreadcon_core\.so([.][^]]*)?\]'; then
  printf '%s\n' 'linked dseams must declare a readcon shared-library dependency' >&2
  exit 1
fi
if printf '%s\n' "$symbols" | grep -Eq '[[:space:]](dlopen|dlsym|dladdr)(@.*)?$'; then
  printf '%s\n' 'linked dseams must not resolve reader symbols at runtime' >&2
  exit 1
fi
printf '%s\n' 'linked readcon frame-count ABI verified'
