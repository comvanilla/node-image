#!/bin/bash
# test.sh <image> <debug-image>: the proofs every build must pass. Needs docker and readelf on the runner.
# Prints PASS/FAIL per proof; exits 1 on any FAIL.
set -uo pipefail
image="$1"; debug="$2"
here="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
. <(grep -E '^[A-Z0-9_]+_VERSION=' "$here/sources.lock")
work="$(mktemp -d)"; name="node-test-$$"
trap 'docker rm -f "$name" >/dev/null 2>&1; rm -rf "$work"' EXIT
failed=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; failed=$((failed + 1)); }

for i in "$image" "$debug"; do
  v="$(docker run --rm "$i" --version 2>&1)"
  [ "$v" = "v$NODE_VERSION" ] && pass "$i: version $NODE_VERSION" || fail "$i: version: $v"
  u="$(docker run --rm "$i" -p 'process.getuid()' 2>&1)"
  [ "$u" = 65532 ] && pass "$i: runs as uid 65532" || fail "$i: uid: $u"
done

o="$(docker run --rm "$image" -e "
  require('node:crypto').createHash('sha256').update('x').digest('hex');
  require('node:zlib').brotliCompressSync('x');
  new Intl.DateTimeFormat('pt-BR', { timeZone: 'America/Sao_Paulo' }).format(new Date());
  if (require('node:tls').rootCertificates.length === 0) throw new Error('no root certificates');
  console.log('ok');" 2>&1)"
[ "$o" = ok ] && pass "crypto, zlib, ICU, time zones and root certificates" || fail "runtime: $(tail -2 <<<"$o")"

o="$(docker run --rm "$image" -p "
  const fs = require('node:fs');
  const path = ['/bin/sh', '/bin/bash', '/busybox', '/usr/bin/apt', '/usr/bin/dpkg', '/usr/local/bin/npm',
    '/usr/local/bin/npx', '/usr/local/bin/corepack', '/usr/local/lib/node_modules'].filter((p) => fs.existsSync(p));
  path.join(' ')" 2>&1)"
[ -z "$o" ] && pass "release: no shell, no package manager, no npm" || fail "release carries: $o"
docker run --rm --entrypoint /bin/sh "$image" -c true >/dev/null 2>&1 \
  && fail "release: a shell runs" || pass "release: no shell to run"
o="$(docker run --rm --entrypoint sh "$debug" -c 'node --version' 2>&1)"
[ "$o" = "v$NODE_VERSION" ] && pass "debug: shell present, node on PATH" || fail "debug: $o"

# Shared libraries: only the C library family from the base, plus libstdc++, libgcc_s and libatomic copied with their records.
docker create --name "$name" "$image" >/dev/null
docker cp "$name:/usr/local/bin/node" "$work/node" >/dev/null
bad=""
for lib in $(readelf -d "$work/node" | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p'); do
  case "$lib" in
    libc.so.*|libm.so.*|libdl.so.*|libpthread.so.*|ld-linux*) ;;
    libstdc++.so.*|libgcc_s.so.*|libatomic.so.*) docker cp "$name:/usr/lib/x86_64-linux-gnu/$lib" "$work/" >/dev/null 2>&1 || bad="$bad $lib(missing)" ;;
    *) bad="$bad $lib" ;;
  esac
done
[ -z "$bad" ] && pass "no shared library besides the C library, libstdc++, libgcc_s and libatomic" || fail "libraries:$bad"
for pkg in libstdc++6 libgcc-s1 libatomic1; do
  docker cp "$name:/var/lib/dpkg/status.d/$pkg" "$work/" >/dev/null 2>&1 && pass "package record of $pkg" \
    || fail "no package record of $pkg"
done

echo "${failed} failed"
[ "$failed" = 0 ]
