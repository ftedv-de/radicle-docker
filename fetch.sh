#!/bin/sh
set -eu
export LC_ALL=C
case "$1" in amd64) arch=x86_64;; arm64) arch=aarch64;; *) exit 1;; esac
mkdir -p /out /tmp/releases
cd /tmp/releases

# Trusted fingerprints pinned from https://radicle.dev/download
fetch() {
  base="$1"
  file="$2-$3-$arch-unknown-linux-musl.tar.xz"
  shift 3
  echo "Downloading $file"
  curl -fsSLO "$base/$file"
  curl -fsSLO "$base/$file.sig"
  curl -fsSLO "$base/$file.sha256"
  echo "Verifying SSH signature for $file"
  if ! result=$(ssh-keygen -Y check-novalidate -n file -s "$file.sig" < "$file" 2>&1); then
    printf '%s\n' "$result" >&2
    exit 1
  fi
  printf '%s\n' "$result"
  trusted=false
  for fingerprint in "$@"; do
    if [ "$result" = "Good \"file\" signature with ED25519 key $fingerprint" ]; then
      trusted=true
      break
    fi
  done
  if [ "$trusted" != true ]; then
    echo "Signature valid but signing key not in pinned trusted fingerprint list" >&2
    exit 1
  fi
  echo "Verifying archive checksum"
  sha256sum -c "$file.sha256"
  echo "Extracting verified $file"
  tar -xJf "$file" --strip-components=1 -C /out
}
fetch "https://files.radicle.dev/releases/$2" radicle "$2" \
  SHA256:iTDjRHSIaoL8dpHbQ0mv+y0IQqPufGl2hQwk4TbXFlw \
  SHA256:vV38nW5eSWfTMITdAoMCBOFzEEr0bDMXjSWHpwrpsKY
fetch "https://files.radicle.dev/releases/radicle-httpd/$3" radicle-httpd "$3" \
  SHA256:s/6EWLSAoeZWREZxj8vr6FtM6NaDjWhwsGB80eoaSzs
