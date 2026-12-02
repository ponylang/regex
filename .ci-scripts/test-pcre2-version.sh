#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 || -z "$1" || -z "$2" ]]; then
  echo "Usage: $0 <pcre2-version> <sha256>" >&2
  exit 1
fi

version="$1"
sha256="$2"

workdir="$(mktemp -d)"
cleanup() {
  rm -rf "${workdir}"
}
trap cleanup EXIT

prefix="${workdir}/pcre2"
build_dir="${workdir}/build"
tarball="${workdir}/pcre2-${version}.tar.gz"
url="https://github.com/PCRE2Project/pcre2/releases/download/pcre2-${version}/pcre2-${version}.tar.gz"

curl -fsSL --connect-timeout 30 --max-time 300 --retry 3 --retry-delay 5 \
  -o "${tarball}" "${url}"
printf '%s  %s\n' "${sha256}" "${tarball}" | sha256sum -c -

tar -xzf "${tarball}" -C "${workdir}"

# Build a shared library so ldd can verify that built binaries resolve the
# target libpcre2-8.so at runtime rather than the container's system copy.
(
  cd "${workdir}/pcre2-${version}"
  ./configure --prefix="${prefix}" --enable-jit --enable-shared --disable-static
  make -j"$(nproc)"
  make install
)

installed_version="$("${prefix}/bin/pcre2-config" --version)"
if [[ "${installed_version}" != "${version}" ]]; then
  echo "Expected PCRE2 ${version}, got ${installed_version}" >&2
  exit 1
fi

probe_c="${workdir}/probe.c"
probe_bin="${workdir}/probe"
cat > "${probe_c}" << 'EOF'
#define PCRE2_CODE_UNIT_WIDTH 8
#include <pcre2.h>
#include <stdio.h>
#include <string.h>

int main(int argc, char **argv) {
  if (argc != 2) {
    return 2;
  }
  char ver[64];
  int n = pcre2_config(PCRE2_CONFIG_VERSION, ver);
  if (n <= 0) {
    fprintf(stderr, "pcre2_config(PCRE2_CONFIG_VERSION) failed\n");
    return 1;
  }
  uint32_t jit = 0;
  if (pcre2_config(PCRE2_CONFIG_JIT, &jit) != 0) {
    fprintf(stderr, "pcre2_config(PCRE2_CONFIG_JIT) failed\n");
    return 1;
  }
  printf("PCRE2 runtime version: %s (JIT=%u)\n", ver, jit);
  size_t expected_len = strlen(argv[1]);
  if (strncmp(ver, argv[1], expected_len) != 0 ||
      (ver[expected_len] != ' ' && ver[expected_len] != '\0')) {
    fprintf(stderr, "Expected PCRE2 %s, got %s\n", argv[1], ver);
    return 1;
  }
  if (jit != 1) {
    fprintf(stderr, "Expected PCRE2 JIT enabled, got %u\n", jit);
    return 1;
  }
  return 0;
}
EOF

cc -I"${prefix}/include" "${probe_c}" \
  -L"${prefix}/lib" -Wl,-rpath,"${prefix}/lib" -lpcre2-8 \
  -o "${probe_bin}"
env -u LD_LIBRARY_PATH "${probe_bin}" "${version}"

# Use --lib-path (searches ${prefix}/lib before /usr/lib at link time and sets
# DT_RUNPATH) instead of exporting LD_LIBRARY_PATH so unrelated subprocesses do
# not load the built PCRE2. Unset LD_LIBRARY_PATH so an ambient value cannot
# override DT_RUNPATH or mask a missing --lib-path.
make "${build_dir}/regex" config=debug \
  BUILD_DIR="${build_dir}" \
  COMPILE_WITH="corral run -- ponyc --lib-path ${prefix}/lib"

env -u LD_LIBRARY_PATH ldd "${build_dir}/regex" |
  grep -F "=> ${prefix}/lib/libpcre2-8.so"

env -u LD_LIBRARY_PATH make test config=debug \
  BUILD_DIR="${build_dir}" \
  COMPILE_WITH="corral run -- ponyc --lib-path ${prefix}/lib"
