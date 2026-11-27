FROM node:24-bookworm-slim AS explorer
ARG EXPLORER_REF=master
RUN apt-get update && apt-get install -y --no-install-recommends git ca-certificates && rm -rf /var/lib/apt/lists/*
RUN git clone https://github.com/radicle-dev/radicle-gui.git /src && cd /src && git checkout "$EXPLORER_REF" && git rev-parse HEAD > /explorer-revision
WORKDIR /src
RUN npm ci -w explorer
RUN VITE_RUNTIME_CONFIG=true npm run build -w explorer

FROM debian:stable-slim AS binaries
ARG TARGETARCH
ARG RADICLE_VERSION=1.10.3
ARG HTTPD_VERSION=0.30.0
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates openssh-client xz-utils && rm -rf /var/lib/apt/lists/*
COPY fetch.sh /fetch.sh
RUN /fetch.sh "$TARGETARCH" "$RADICLE_VERSION" "$HTTPD_VERSION"

FROM debian:stable-slim
RUN apt-get update && apt-get install -y --no-install-recommends git ca-certificates openssh-client nginx supervisor jq curl tini && rm -rf /var/lib/apt/lists/* && groupadd -g 1000 radicle && useradd -u 1000 -g 1000 -m radicle && mkdir -p /data /run/radicle && chown radicle:radicle /data /run/radicle
COPY --from=binaries /out/bin/ /usr/local/bin/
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
