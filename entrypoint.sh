#!/bin/sh
set -eu
umask 077
if [ ! -w "$RAD_HOME" ]; then echo 'Data directory must be writable by UID 1000/GID 1000' >&2; exit 1; fi
case "$RAD_SEEDING_POLICY" in allow|block) ;; *) exit 1;; esac
case "$RAD_SEEDING_SCOPE" in all|followed) ;; *) exit 1;; esac
for flag in "$ENABLE_HTTPD" "$ENABLE_EXPLORER"; do case "$flag" in true|false) ;; *) exit 1;; esac; done
if [ "$ENABLE_EXPLORER" = true ] && [ "$ENABLE_HTTPD" != true ]; then echo 'Explorer requires HTTPd' >&2; exit 1; fi
# Inspect key material before invoking rad: profile discovery can create empty directories.
if [ -f "$RAD_HOME/keys/radicle.pub" ]; then
  echo 'Using existing Radicle identity'
elif [ -n "$(find "$RAD_HOME/keys" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null || true)" ] || [ -n "$(find "$RAD_HOME/storage" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null || true)" ]; then
  echo 'Existing key or repository data without public identity; refusing to replace identity' >&2
  exit 1
else
  echo 'Initializing Radicle identity'
  printf '%s' "${RAD_PASSPHRASE:-}" | rad auth --alias "$RAD_ALIAS" --stdin
fi
rad self --nid
jq --arg alias "$RAD_ALIAS" --arg policy "$RAD_SEEDING_POLICY" --arg scope "$RAD_SEEDING_SCOPE" --arg external "${RAD_EXTERNAL_ADDRESS:-}" '.node.alias=$alias | .node.listen=["0.0.0.0:8776"] | .node.seedingPolicy={default:$policy,scope:$scope} | .node.externalAddresses=(if $external=="" then [] else [$external] end)' "$RAD_HOME/config.json" > "$RAD_HOME/config.json.tmp"
mv "$RAD_HOME/config.json.tmp" "$RAD_HOME/config.json"
# Optional runtime Explorer config; browser-visible only, never put secrets here.
if [ -n "${RAD_WEB_HOST:-}" ]; then
  jq --arg host "$RAD_WEB_HOST" --arg scheme "${RAD_WEB_SCHEME:-http}" --argjson port "${RAD_WEB_PORT:-8080}" '.nodes.defaultHttpdScheme=$scheme | .nodes.defaultHttpdPort=$port | .preferredSeeds=[{hostname:$host,port:$port,scheme:$scheme}]' /opt/explorer-default.json > /run/radicle/config.json
else
  cp /opt/explorer-default.json /run/radicle/config.json
fi
cat > /run/radicle/supervisord.conf <<CONF
[supervisord]
nodaemon=true
logfile=/dev/null
pidfile=/run/radicle/supervisord.pid
[program:node]
command=radicle-node
priority=10
autorestart=true
stopasgroup=true
killasgroup=true
stdout_logfile=/dev/stdout
stdout_logfile_maxbytes=0
stderr_logfile=/dev/stderr
stderr_logfile_maxbytes=0
[program:httpd]
command=radicle-httpd --listen 127.0.0.1:8081
priority=20
autostart=$ENABLE_HTTPD
autorestart=true
stdout_logfile=/dev/stdout
stdout_logfile_maxbytes=0
stderr_logfile=/dev/stderr
stderr_logfile_maxbytes=0
[program:web]
command=nginx -c /etc/radicle-nginx.conf -g 'daemon off;'
priority=30
autostart=$ENABLE_HTTPD
autorestart=true
stdout_logfile=/dev/stdout
stdout_logfile_maxbytes=0
stderr_logfile=/dev/stderr
stderr_logfile_maxbytes=0
CONF
if [ "$ENABLE_EXPLORER" = true ]; then printf 'root /opt/explorer;\nlocation / { try_files $uri $uri/ /index.html; }\nlocation = /config.json { alias /run/radicle/config.json; }\n' > /run/radicle/web.conf; else printf 'location / { proxy_pass http://127.0.0.1:8081; }\n' > /run/radicle/web.conf; fi
exec supervisord -c /run/radicle/supervisord.conf
