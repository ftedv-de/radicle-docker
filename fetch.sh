#!/bin/sh
set -eu
case "$1" in amd64) arch=x86_64;; arm64) arch=aarch64;; *) exit 1;; esac
mkdir -p /out /tmp/releases
cd /tmp/releases
printf '%s\n' 'node ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIL460KIEccS4881p7PPpiiQBsxF+H5tgC6De6crw9rbU' 'node ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEFsaRqAJ1r6bBFwlcWzJKN7DdjItQDumCNc0wqw6Dvk' > node.signers
printf '%s\n' 'httpd ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPueml1FxzjvwbD7vRZfwoaoyuxLy0L+WLBwSNiVoJe5' > httpd.signers
fetch() {
  file="$2-$3-$arch-unknown-linux-musl.tar.xz"
  curl -fsSLO "$1/$file"
  curl -fsSLO "$1/$file.sig"
  echo "Verifying $file against $4.signers"
  ssh-keygen -Y verify -f "$4.signers" -I "$4" -n file -s "$file.sig" < "$file"
  tar -xJf "$file" --strip-components=1 -C /out
}
fetch "https://files.radicle.dev/releases/$2" radicle "$2" node
fetch "https://files.radicle.dev/releases/radicle-httpd/$3" radicle-httpd "$3" httpd
