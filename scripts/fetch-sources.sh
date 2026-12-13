#!/bin/bash
# fetch-sources.sh <dir>: downloads the Node.js binary of sources.lock into <dir>, checks its sha256 against the lock,
# checks the PGP signature of the release's SHASUMS256.txt with the keys in keys/, and checks that the signed list
# names the same sha256. Any mismatch stops with an error and leaves nothing unverified.
set -euo pipefail
dest="$1"
here="$(cd "$(dirname "$0")/.." && pwd)"
set -a
# shellcheck disable=SC1091
. "$here/sources.lock"
set +a
mkdir -p "$dest"
gnupg="$(mktemp -d)"; trap 'rm -rf "$gnupg"' EXIT
file="$dest/NODE.tar.xz"
curl -fsSL --retry 3 -o "$file" "$NODE_URL"
echo "$NODE_SHA256  $file" | sha256sum -c --quiet - || { echo "sha256 mismatch: NODE $NODE_URL" >&2; exit 1; }
sums="${NODE_URL%/*}/SHASUMS256.txt"
curl -fsSL --retry 3 -o "$dest/SHASUMS256.txt" "$sums"
curl -fsSL --retry 3 -o "$dest/SHASUMS256.txt.sig" "$sums.sig"
gpg --homedir "$gnupg" --batch --quiet --dearmor -o "$gnupg/node.gpg" < <(cat "$here"/keys/*.asc)
gpgv --keyring "$gnupg/node.gpg" "$dest/SHASUMS256.txt.sig" "$dest/SHASUMS256.txt"
grep -qx "$NODE_SHA256  ${NODE_URL##*/}" "$dest/SHASUMS256.txt" \
  || { echo "sha256 of the lock is not in the signed SHASUMS256.txt" >&2; exit 1; }
echo "all sources verified"
