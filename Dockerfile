FROM node:24-bookworm-slim AS explorer
ARG EXPLORER_REF=master
RUN apt-get update && apt-get install -y --no-install-recommends git ca-certificates && rm -rf /var/lib/apt/lists/*
RUN git clone https://github.com/radicle-dev/radicle-gui.git /src && cd /src && git checkout "$EXPLORER_REF" && git rev-parse HEAD > /explorer-revision
WORKDIR /src
RUN npm ci -w explorer
RUN VITE_RUNTIME_CONFIG=true npm run build -w explorer

FROM debian:trixie-slim
ARG RADICLE_VERSION=1.10.3-1
ARG HTTPD_VERSION=0.29.0-1
ENV DEBIAN_FRONTEND=noninteractive
# Prevent package post-install scripts from starting services during the build.
RUN printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d && chmod +x /usr/sbin/policy-rc.d \
    && apt-get update && apt-get install -y --no-install-recommends git ca-certificates openssh-client nginx supervisor jq curl tini \
    && curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' https://radicle.dev/apt/radicle-archive-keyring.deb -o /tmp/radicle-archive-keyring.deb \
    && chmod a+r /tmp/radicle-archive-keyring.deb \
    && apt-get install -y --no-install-recommends /tmp/radicle-archive-keyring.deb \
    && test -s /usr/share/radicle/radicle-archive-keyring.asc \
    && printf '%s\n' 'deb [signed-by=/usr/share/radicle/radicle-archive-keyring.asc] https://radicle.dev/apt release main' > /etc/apt/sources.list.d/radicle.list \
    && apt-get -o APT::Update::Error-Mode=any update \
    && apt-cache policy radicle radicle-httpd \
    && apt-get install -y --no-install-recommends "radicle=${RADICLE_VERSION}" "radicle-httpd=${HTTPD_VERSION}" \
    && command -v rad && command -v radicle-node && command -v git-remote-rad && command -v radicle-httpd \
    && dpkg-query -W radicle radicle-httpd \
    && rm -f /tmp/radicle-archive-keyring.deb /usr/sbin/policy-rc.d \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd -g 1000 radicle-runtime && useradd -u 1000 -g 1000 -m -d /home/radicle radicle-runtime \
    && mkdir -p /data /run/radicle && chown 1000:1000 /data /run/radicle
COPY --from=explorer /src/explorer/build/ /opt/explorer/
COPY --from=explorer /src/explorer/config/default.json /opt/explorer-default.json
COPY --from=explorer /explorer-revision /opt/explorer-revision
COPY entrypoint.sh /usr/local/bin/entrypoint
COPY nginx.conf /etc/radicle-nginx.conf
ENV RAD_HOME=/data HOME=/home/radicle RAD_ALIAS=ftEDV-Seed RAD_SEEDING_POLICY=block RAD_SEEDING_SCOPE=all ENABLE_HTTPD=true ENABLE_EXPLORER=true
USER 1000:1000
VOLUME ["/data"]
EXPOSE 8776 8080
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s CMD rad node status >/dev/null 2>&1 || exit 1
ENTRYPOINT ["/usr/bin/tini","--","/usr/local/bin/entrypoint"]
