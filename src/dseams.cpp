#include <algorithm>
#include <vector>

#include <cpp11.hpp>
#include <cpp11/data_frame.hpp>
#include <cpp11/doubles.hpp>
#include <cpp11/integers.hpp>
#include <cpp11/logicals.hpp>
#include <cpp11/strings.hpp>

#include "dseams_r_io.h"
#define SEAMS_LANG_DISABLE_DEPRECATED
#include "seams_lang.h"

#include <R_ext/Rdynload.h>

extern "C" void seams_register_ccallables(DllInfo* dll);

#ifndef SEAMS_STATIC
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <unistd.h>
#endif

#ifdef _OPENMP
#include <omp.h>
#endif

using namespace cpp11::literals;

using frame_ptr = cpp11::external_pointer<seams_frame, seams_frame_free>;

namespace {

const char *ice_name(int label) {
  static const char *names[9] = {
      "cubic",     "hexagonal", "water",         "interfacial", "clathrate",
      "interClathrate", "unclassified", "reCubic", "reHex"};
  if (label < 0 || label > 8) {
    return "unclassified";
  }
  return names[label];
}

bool path_ext_is(const std::string &path, const char *ext) {
  const auto dot = path.find_last_of('.');
  if (dot == std::string::npos) {
    return false;
  }
  return path.compare(dot + 1, std::string::npos, ext) == 0;
}

#ifndef SEAMS_STATIC
/* A linked build does not receive the engine's reader macros. One frame
 * of each family tells us whether that library was built with the reader.
 * An engine without it says the reader is "not in this build". */
bool linked_reader(const char *suffix, const char *body) {
  const char *dir = std::getenv("TMPDIR");
  if (dir == nullptr || dir[0] == '\0') {
    dir = "/tmp";
  }
  std::string pattern = std::string(dir) + "/dseamsXXXXXX";
  std::vector<char> name(pattern.begin(), pattern.end());
  name.push_back('\0');
  const int fd = mkstemp(name.data());
  if (fd < 0) {
    cpp11::stop("cannot create a temporary file to identify readers");
  }
  if (close(fd) != 0) {
    std::remove(name.data());
    cpp11::stop("cannot create a temporary file to identify readers");
  }
  std::string path = std::string(name.data()) + suffix;
  if (std::rename(name.data(), path.c_str()) != 0) {
    std::remove(name.data());
    cpp11::stop("cannot name a temporary file to identify readers");
  }
  FILE *out = std::fopen(path.c_str(), "w");
  if (out == nullptr) {
    std::remove(path.c_str());
    cpp11::stop("cannot write a temporary file to identify readers");
  }
  const std::size_t bytes = std::strlen(body);
  const bool wrote = std::fwrite(body, 1, bytes, out) == bytes;
  const bool closed = std::fclose(out) == 0;
  if (!wrote || !closed) {
    std::remove(path.c_str());
    cpp11::stop("cannot write a temporary file to identify readers");
  }
  seams_frame *held = seams_frame_read(path.c_str(), 1, -1);
  std::remove(path.c_str());
  if (held != nullptr) {
    seams_frame_free(held);
    return true;
  }
  const char *err = seams_lang_last_error();
  return err == nullptr || std::strstr(err, "not in this build") == nullptr;
}
#endif

seams_frame *need(SEXP ptr) {
  frame_ptr xp(ptr);
  seams_frame *frame = xp.get();
  if (frame == nullptr) {
    cpp11::stop("empty dseams frame");
  }
  return frame;
}

} // namespace

[[cpp11::register]]
cpp11::sexp read_frame_(std::string path, int frame, int type_filter) {
  seams_frame *held = seams_frame_read(path.c_str(), frame, type_filter);
  if (held == nullptr) {
    cpp11::stop("%s", seams_lang_last_error());
  }
  return cpp11::sexp(static_cast<SEXP>(frame_ptr(held)));
}

// n rows of x, y and z as n triples, with nine numbers for the cell.
static std::vector<double> triples_of(cpp11::doubles_matrix<> xyz, cpp11::doubles box) {
  if (xyz.ncol() != 3 || box.size() != 9) {
    cpp11::stop("a frame needs three coordinates for each atom and nine numbers for the cell");
  }
  const std::size_t n = static_cast<std::size_t>(xyz.nrow());
  std::vector<double> out(3 * n);
  for (std::size_t i = 0; i < n; ++i) {
    for (std::size_t k = 0; k < 3; ++k) {
      out[3 * i + k] = xyz(static_cast<int>(i), static_cast<int>(k));
    }
  }
  return out;
}

static const int *ints_or_null(SEXP values, int n) {
  if (Rf_isNull(values)) {
    return nullptr;
  }
  if (TYPEOF(values) != INTSXP || Rf_xlength(values) != n) {
    cpp11::stop("expected one integer for each atom");
  }
  return INTEGER(values);
}

[[cpp11::register]]
cpp11::sexp frame_from_arrays_(cpp11::doubles_matrix<> xyz, cpp11::doubles box, SEXP types,
                               SEXP ids, SEXP molecules) {
  const std::vector<double> places = triples_of(xyz, box);
  const int n = xyz.nrow();
  seams_frame *held =
      seams_frame_from_species(places.data(), n, REAL(box.data()), ints_or_null(types, n),
                               ints_or_null(ids, n), ints_or_null(molecules, n));
  if (held == nullptr) {
    cpp11::stop("%s", seams_lang_last_error());
  }
  return cpp11::sexp(static_cast<SEXP>(frame_ptr(held)));
}

[[cpp11::register]]
void frame_set_positions_(SEXP ptr, cpp11::doubles_matrix<> xyz, cpp11::doubles box) {
  const std::vector<double> places = triples_of(xyz, box);
  if (seams_frame_set_positions(need(ptr), places.data(), xyz.nrow(), REAL(box.data())) != 0) {
    cpp11::stop("%s", seams_lang_last_error());
  }
}

// CON and convel use the readcon-core frame counter from seams_call.c.
extern "C" int dseams_readcon_nframes(const char *path, const char **message);

[[cpp11::register]]
int nframes_(std::string path) {
  if (path_ext_is(path, "con") || path_ext_is(path, "convel")) {
    const char *message = nullptr;
    const int n = dseams_readcon_nframes(path.c_str(), &message);
    if (n < 0) {
      cpp11::stop("%s", message == nullptr ? "unreadable trajectory" : message);
    }
    return n;
  }
  const int n = seams_lang_path_nframes(path.c_str());
  if (n < 0) {
    cpp11::stop("%s", seams_lang_last_error());
  }
  return n;
}

[[cpp11::register]]
cpp11::logicals readers_() {
  bool chemfiles = false;
  bool readcon = false;
#ifdef SEAMS_STATIC
#ifdef SEAMS_HAS_CHEMFILES
  chemfiles = true;
#endif
#ifdef SEAMS_HAS_READCON
  readcon = true;
#endif
#else
  static int known = 0;
  static bool chem_cached = false;
  static bool con_cached = false;
  if (known == 0) {
    chem_cached = linked_reader(
        ".pdb",
        "ATOM      1  O   HOH     1       1.000   2.000   3.000  1.00  0.00           O\n"
        "END\n");
    con_cached = linked_reader(
        ".con",
        "Random Number Seed\n"
        "{\"con_spec_version\":2}\n"
        "20.0\t20.0\t20.0\n"
        "90.0\t90.0\t90.0\n"
        "0 0\n"
        "218 0 1\n"
        "1\n"
        "1\n"
        "15.999000\n"
        "O\n"
        "Coordinates of Component 1\n"
        "   1.000    2.000    3.000 0    1\n");
    known = 1;
  }
  chemfiles = chem_cached;
  readcon = con_cached;
#endif
  cpp11::writable::logicals out(4);
  out[0] = true;
  out[1] = true;
  out[2] = chemfiles;
  out[3] = readcon;
  cpp11::writable::strings names(4);
  names[0] = "lammps";
  names[1] = "xyz";
  names[2] = "chemfiles";
  names[3] = "readcon";
  out.attr("names") = names;
  return out;
}

[[cpp11::register]]
int nop_(SEXP ptr) { return seams_frame_nop(need(ptr)); }

[[cpp11::register]]
cpp11::doubles positions_(SEXP ptr) {
  seams_frame *frame = need(ptr);
  const int n = seams_frame_nop(frame);
  const double *xyz = seams_frame_positions(frame);
  cpp11::writable::doubles out(static_cast<R_xlen_t>(n) * 3);
  for (R_xlen_t i = 0; i < out.size(); ++i) {
    out[i] = xyz[static_cast<std::size_t>(i)];
  }
  return out;
}

[[cpp11::register]]
cpp11::data_frame chill_plus_(SEXP ptr, double cutoff, int type,
                              std::string graph, std::string rule) {
  seams_frame *frame = need(ptr);
  const int n = seams_frame_nop(frame);
  std::vector<int> labels(static_cast<std::size_t>(n));
  int counts[9] = {};
  if (seams_frame_chill_plus_rule(frame, cutoff, type, graph.c_str(),
                                  rule.c_str(), labels.data(), counts) != 0) {
    cpp11::stop("%s", seams_lang_last_error());
  }
  const int *types = seams_frame_types(frame);
  const int *ids = seams_frame_ids(frame);
  cpp11::writable::integers atom(n);
  cpp11::writable::integers type_col(n);
  cpp11::writable::integers label(n);
  cpp11::writable::strings name(n);
  for (int i = 0; i < n; ++i) {
    atom[i] = ids != nullptr ? ids[i] : i + 1;
    type_col[i] = types != nullptr ? types[i] : NA_INTEGER;
    label[i] = labels[static_cast<std::size_t>(i)];
    name[i] = ice_name(label[i]);
  }
  cpp11::writable::data_frame out(
      {"atom"_nm = atom, "type"_nm = type_col, "label"_nm = label,
       "name"_nm = name});
  out.attr("counts") = cpp11::writable::integers(counts, counts + 9);
  return out;
}

[[cpp11::register]]
cpp11::data_frame rings_(SEXP ptr, double cutoff, int type, std::string graph,
                         int max_depth) {
  seams_frame *frame = need(ptr);
  std::vector<int> counts(static_cast<std::size_t>(max_depth + 1), 0);
  if (seams_frame_rings(frame, cutoff, type, graph.c_str(), max_depth,
                        counts.data(), static_cast<int>(counts.size())) != 0) {
    cpp11::stop("%s", seams_lang_last_error());
  }
  int rows = 0;
  for (int size = 3; size <= max_depth; ++size) {
    if (counts[static_cast<std::size_t>(size)] > 0) {
      ++rows;
    }
  }
  cpp11::writable::integers size_col(rows);
  cpp11::writable::integers n_col(rows);
  int row = 0;
  for (int size = 3; size <= max_depth; ++size) {
    const int n = counts[static_cast<std::size_t>(size)];
    if (n == 0) {
      continue;
    }
    size_col[row] = size;
    n_col[row] = n;
    ++row;
  }
  return cpp11::writable::data_frame({"size"_nm = size_col, "n"_nm = n_col});
}

[[cpp11::register]]
cpp11::data_frame steinhardt_(SEXP ptr, double cutoff, int type, int order_l,
                                std::string graph) {
  seams_frame *frame = need(ptr);
  const int n = seams_frame_nop(frame);
  std::vector<double> ql(static_cast<std::size_t>(n));
  std::vector<double> qlbar(static_cast<std::size_t>(n));
  const int rc = graph.empty()
                     ? seams_frame_steinhardt(frame, cutoff, type, order_l, ql.data(),
                                              qlbar.data())
                     : seams_frame_steinhardt_graph(frame, cutoff, type, order_l,
                                                    graph.c_str(), ql.data(), qlbar.data());
  if (rc != 0) {
    cpp11::stop("%s", seams_lang_last_error());
  }
  const int *ids = seams_frame_ids(frame);
  cpp11::writable::integers atom(n);
  cpp11::writable::doubles ql_col(n);
  cpp11::writable::doubles bar_col(n);
  for (int i = 0; i < n; ++i) {
    atom[i] = ids != nullptr ? ids[i] : i + 1;
    ql_col[i] = ql[static_cast<std::size_t>(i)];
    bar_col[i] = qlbar[static_cast<std::size_t>(i)];
  }
  cpp11::writable::data_frame out(
      {"atom"_nm = atom, "ql"_nm = ql_col, "qlbar"_nm = bar_col});
  out.attr("order_l") = order_l;
  return out;
}

[[cpp11::register]]
cpp11::data_frame q4_q6_(SEXP ptr, double cutoff, int type) {
  seams_frame *frame = need(ptr);
  const int n = seams_frame_nop(frame);
  std::vector<double> q4(static_cast<std::size_t>(n));
  std::vector<double> q6(static_cast<std::size_t>(n));
  std::vector<double> q4bar(static_cast<std::size_t>(n));
  std::vector<double> q6bar(static_cast<std::size_t>(n));
  if (seams_frame_q4_q6(frame, cutoff, type, q4.data(), q6.data(), q4bar.data(),
                       q6bar.data()) != 0) {
    cpp11::stop("%s", seams_lang_last_error());
  }
  const int *ids = seams_frame_ids(frame);
  cpp11::writable::integers atom(n);
  cpp11::writable::doubles q4_col(n);
  cpp11::writable::doubles q6_col(n);
  cpp11::writable::doubles q4bar_col(n);
  cpp11::writable::doubles q6bar_col(n);
  for (int i = 0; i < n; ++i) {
    atom[i] = ids != nullptr ? ids[i] : i + 1;
    q4_col[i] = q4[static_cast<std::size_t>(i)];
    q6_col[i] = q6[static_cast<std::size_t>(i)];
    q4bar_col[i] = q4bar[static_cast<std::size_t>(i)];
    q6bar_col[i] = q6bar[static_cast<std::size_t>(i)];
  }
  return cpp11::writable::data_frame(
      {"atom"_nm = atom, "q4"_nm = q4_col, "q6"_nm = q6_col,
       "q4bar"_nm = q4bar_col, "q6bar"_nm = q6bar_col});
}

[[cpp11::register]]
cpp11::data_frame cages_(SEXP ptr, double cutoff, int type, int k,
                         std::string graph) {
  seams_frame *frame = need(ptr);
  const int n = seams_frame_nop(frame);
  std::vector<int> per(static_cast<std::size_t>(n));
  int n_hex = 0, n_cubic = 0, n_water = 0, n_both = 0;
  if (seams_frame_cages(frame, cutoff, type, k, graph.c_str(), 0, per.data(),
                        &n_hex, &n_cubic, &n_water, &n_both) != 0) {
    cpp11::stop("%s", seams_lang_last_error());
  }
  const int *ids = seams_frame_ids(frame);
  cpp11::writable::integers atom(n);
  cpp11::writable::integers cage(n);
  static const char *cage_name[] = {"water", "hexagonal", "cubic", "both"};
  cpp11::writable::strings name(n);
  for (int i = 0; i < n; ++i) {
    atom[i] = ids != nullptr ? ids[i] : i + 1;
    const int code = per[static_cast<std::size_t>(i)];
    cage[i] = code;
    name[i] = cage_name[code >= 0 && code <= 3 ? code : 0];
  }
  cpp11::writable::data_frame out(
      {"atom"_nm = atom, "cage"_nm = cage, "name"_nm = name});
  out.attr("n_ih") = n_hex;
  out.attr("n_ic") = n_cubic;
  out.attr("n_water") = n_water;
  out.attr("n_both") = n_both;
  return out;
}

[[cpp11::register]]
double jump_tau90_(SEXP first, SEXP second, double dt, int oxygen_type,
                    int hydrogen_type) {
  const seams_frame *a = need(first);
  const seams_frame *b = need(second);
  double tau = 0.0;
  if (seams_frames_jump_tau90(a, b, dt, oxygen_type, hydrogen_type, &tau) != 0) {
    cpp11::stop("%s", seams_lang_last_error());
  }
  return tau;
}

[[cpp11::register]]
cpp11::integers signature_cages_(SEXP ptr, double cutoff, int type,
                                 std::string graph, std::string spec) {
  seams_frame *frame = need(ptr);
  int n_cages = 0;
  int n_atoms = 0;
  if (seams_frame_signature(frame, cutoff, type, graph.c_str(), spec.c_str(),
                            &n_cages, &n_atoms) != 0) {
    cpp11::stop("%s", seams_lang_last_error());
  }
  cpp11::writable::integers out(2);
  out[0] = n_cages;
  out[1] = n_atoms;
  return out;
}

[[cpp11::register]]
cpp11::integers symmetry_(SEXP ptr, double shell_rmsd) {
  seams_frame *frame = need(ptr);
  const int n = seams_frame_nop(frame);
  std::vector<int> raw(static_cast<std::size_t>(std::max(n, 0)));
  if (n > 0 && seams_frame_symmetry(frame, shell_rmsd, raw.data()) != 0) {
    cpp11::stop("%s", seams_lang_last_error());
  }
  cpp11::writable::integers labels(n);
  for (int i = 0; i < n; ++i) {
    labels[i] = raw[static_cast<std::size_t>(i)];
  }
  return labels;
}

[[cpp11::register]]
void set_threads_(int n) {
#ifdef _OPENMP
  omp_set_num_threads(n < 1 ? 1 : n);
#else
  (void)n;
#endif
}

[[cpp11::register]]
int get_threads_() {
#ifdef _OPENMP
  return omp_get_max_threads();
#else
  return 1;
#endif
}

[[cpp11::register]]
std::string lang_version_() { return seams_lang_version(); }

// Test hooks for the checked sprintf wrappers in dseams_r_io.cpp. A
// negative size stands for the (size_t)-1 that Darwin passes when the
// object size is unknown.
namespace {

std::size_t object_size_arg(double size) {
  return size < 0 ? static_cast<std::size_t>(-1) : static_cast<std::size_t>(size);
}

} // namespace

[[cpp11::register]]
double sprintf_capacity_(double size) {
  return static_cast<double>(dseams_r::sprintf_capacity(object_size_arg(size)));
}

[[cpp11::register]]
std::string sprintf_chk_(std::string text, double size) {
  const std::size_t object_size = object_size_arg(size);
  // The buffer holds the text or object_size bytes, whichever is larger,
  // so the call writes inside it whatever the size says.
  std::vector<char> buf(std::max(text.size() + 1,
                                 size < 0 ? std::size_t{0} : object_size), '\0');
  cpp11::unwind_protect([&] {
    dseams_r_sprintf_chk(buf.data(), 1, object_size, "%s", text.c_str());
  });
  return std::string(buf.data());
}

[[cpp11::register]]
int sprintf_result_(int size, double capacity) {
  int out = 0;
  cpp11::unwind_protect([&] {
    out = dseams_r::checked_sprintf(size, object_size_arg(capacity));
  });
  return out;
}

// cpp11 calls this from R_init_dseams after it registers the frame API.
// The seams_r_* bodies stay in this library. dseams_capi links them.
[[cpp11::init]]
void seams_register_callables(DllInfo* dll) { seams_register_ccallables(dll); }
