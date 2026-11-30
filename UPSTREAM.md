# Symbol collision: `seams_path_nframes` and `seams_last_error`

`libseams` (`include/seams.h`) and `libseams_lang`
(`bindings/cxx/seams_lang.h`) each declare two C symbols of the same
name. At the seams-core tag `v2.15.0`
(`be7f65a69f76e7569f4b6482111f376a038c6a9d`) the declarations are:

| Symbol | `libseams` | `libseams_lang` |
|---|---|---|
| `seams_path_nframes` | `seams_status seams_path_nframes(const char *path, size_t *nframes)` | `int seams_path_nframes(const char *path)` |
| `seams_last_error` | `const char *seams_last_error(void)` | `const char *seams_last_error(void)` |

No other name is declared by both headers. `seams_last_error_message`
belongs only to `libseams`.

The two `seams_path_nframes` functions do not agree on a readcon file.
`src/seams_call.c` records that the language function is a one-argument
counter that returns `0` for a readcon file and does not write a count.
The C API writes the count through `nframes` and returns a
`seams_status`. A call compiled against the C API and bound to the
language symbol therefore sees a success code and leaves the caller's
`size_t` at whatever it was initialized to.

A dynamic loader binds one definition for the whole process. A linked
build links `-lseams_lang` before `-lseams` (`configure`). That order
is required: `dseams.cpp` calls the one-argument form for a path that
is not `.con` or `.convel`, and it calls `seams_last_error`. With
`-lseams` first the `seams_path_nframes` call binds to the
two-argument function, which writes through a second pointer the
caller did not pass, and `seams_last_error` binds to the `libseams`
function of the same signature, which reports the C API error state
and misses errors set by the language functions. Swapping the link
line is not a fix.

The bundled engine does not have the collision. `tools/vendor.sh`
copies both translation units and rewrites the copied header. The
package link puts them in one shared object. `tools/vendor.sh`
inserts

```c
#define seams_last_error seams_lang_last_error
#define seams_path_nframes seams_lang_path_nframes
```

into the copied `seams_lang.h`, so the language definitions are
emitted under the `seams_lang_` names. The bundled `configure` path
and `src/Makevars.win` build that copy with `SEAMS_STATIC`. The
direct two-argument call stays in that build.

A linked build cannot rename an already-built `libseams_lang`.
`src/seams_call.c` resolves `seams_path_nframes` from the object that
exports `seams_system_create` (`libseams_lang` does not declare it).
The lookup is `dladdr` of `seams_system_create`, then `dlopen` of that
file with `RTLD_LAZY` and `RTLD_LOCAL`, then `dlsym`. `nframes()`
sends `.con` through this counter and `.convel` through readcon-core.
`dseams.cpp` still calls the language `seams_last_error`, and the C
API side uses `seams_last_error_message`, so this package does not
rebind `seams_last_error`.

## What seams-core can change

Rename the two language definitions, and the declarations in
`bindings/cxx/seams_lang.h`, to `seams_lang_path_nframes` and
`seams_lang_last_error`. Leave the `include/seams.h` names as they
are: those are the `SEAMS_ABI` 1 entries. The `seams_lang_` spellings
are what `tools/vendor.sh` already forces on the bundled copy, so a
seams-core change of that shape matches this package.

The language names are the C ABI shared by the Python, R, and Julia
fronts, so the rename is an ABI break for `libseams_lang` and needs a
coordinated bump. After it ships, a linked `dseams` can call
`seams_path_nframes` directly and drop the `dlopen` lookup, and
`tools/vendor.sh` can drop the two `#define` lines.

Symbol versions do not replace the rename. They are an ELF feature,
and the same pair of libraries is built for macOS and Windows.
