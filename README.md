# Radicle All-in-One (Entwurf)

Unofficial packaging of official Radicle APT packages and Explorer source. Node/CLI and HTTPd are installed at the current candidate versions from the official release APT repository. Debian trixie is used for runtime. The build bootstraps trust using the keyring package downloaded over HTTPS from the official Radicle website, then uses APT's signed repository metadata to authenticate packages. No unsigned package overrides or SSH release archive downloads are used. Package versions are intentionally not pinned because the release repository may remove superseded versions. The build logs record installed versions via dpkg-query, and CI smoke-tests the image before publishing. Rebuilding the same commit may therefore produce different package versions. Explorer currently uses master (recorded in /opt/explorer-revision); pin EXPLORER_REF to a tested commit before production. No Docker build was possible in the authoring environment. CI smoke test gates publication but does not test browser compatibility or peer replication.

## Local test on Unraid

```sh
mkdir -p /mnt/user/appdata/radicle
chown 1000:1000 /mnt/user/appdata/radicle
chmod 700 /mnt/user/appdata/radicle
RAD_WEB_HOST=YOUR_UNRAID_IP docker compose up -d --build
docker logs Radicle
docker exec Radicle rad self --nid
```

Open http://YOUR_UNRAID_IP:8080; choose your node in Explorer. Set RAD_WEB_PORT if host port is changed. Keep HTTP private or behind authentication/TLS. Seed policy block limits replication, not access control. Back up /data including keys. Default seed identity is unencrypted; use a separate identity for development. Optional RAD_PASSPHRASE is visible in Docker metadata if passed as an environment variable. Startup applies alias, listen address, seed policy and external address from environment each time. Use RAD_EXTERNAL_ADDRESS=host:8776 and router forwarding only if wanted.

## GitHub

Workflow builds and smoke-tests amd64 before pushing latest and commit tags to GHCR. Set package visibility to public if desired for unauthenticated Unraid pulls. Import unraid/radicle.xml only after a successful publication. For local builds use radicle-local:dev instead.

APT documentation: https://radicle.dev/download

Sources: https://radicle.dev/download ; https://radicle.dev/guides/seeder ; https://github.com/radicle-dev/radicle-gui
