ARG RUST_VERSION=1
ARG NODE_VERSION=24

FROM rust:${RUST_VERSION}-slim-trixie AS rust-toolchain
FROM node:${NODE_VERSION}-trixie-slim AS node-runtime

FROM debian:trixie-slim

RUN groupadd -g 1000 laravel \
 && useradd -m -u 1000 -g laravel -s /bin/bash laravel

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bash \
      curl \
      ca-certificates \
      tzdata \
      supervisor \
      procps \
      git \
      zip \
      nano \
      tree \
      jq \
      gettext-base \
      default-mysql-client \
      sqlite3 \
      gcc \
      libc6-dev \
      pkg-config \
 && rm -rf /var/lib/apt/lists/*

COPY --from=rust-toolchain /usr/local/rustup /usr/local/rustup
COPY --from=rust-toolchain /usr/local/cargo /usr/local/cargo
COPY --from=node-runtime /usr/local/bin/node /usr/local/bin/node
COPY --from=node-runtime /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/npm
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
 && ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx

# PGDG client: Debian's own postgresql-client 17 fails against PG18 servers ("pg_dump: server version mismatch")
RUN install -d /usr/share/postgresql-common/pgdg \
 && curl --retry 5 --retry-all-errors --retry-delay 3 -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc \
      -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc \
 && echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt $(. /etc/os-release && echo $VERSION_CODENAME)-pgdg main" \
      > /etc/apt/sources.list.d/pgdg.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends postgresql-client-18 \
 && rm -rf /var/lib/apt/lists/*

RUN curl --retry 5 --retry-all-errors --retry-delay 3 -fsS -o /tmp/installer.sh https://starship.rs/install.sh && sh /tmp/installer.sh -y -b /usr/local/bin && rm /tmp/installer.sh

RUN mkdir -p /home/laravel/.config \
 && printf '%s\n' 'eval "$(starship init bash)"' > /home/laravel/.bashrc
COPY src/shared/starship.toml /home/laravel/.config/starship.toml
RUN chown -R laravel:laravel /home/laravel/.bashrc /home/laravel/.config

COPY src/shared/scripts/entrypoint-partials/log.sh /scripts/entrypoint-partials/log.sh
COPY src/compiled-runtime/scripts/ /scripts/
COPY src/shared/scripts/healthcheck.sh /scripts/healthcheck.sh
COPY src/rust/banner.txt /scripts/banner.txt
COPY src/rust/scheduler.sh /scripts/scheduler.sh
COPY src/shared/supervisor/supervisor-header.conf /etc/supervisor/conf.d/supervisor-header.conf
COPY src/compiled-runtime/supervisor/ /etc/supervisor/conf.d/
COPY src/rust/scripts/ /scripts/
COPY src/rust/supervisor/ /etc/supervisor/conf.d/

RUN chmod +x /scripts/entrypoint.sh /scripts/healthcheck.sh /scripts/scheduler.sh \
 && touch /etc/supervisor/conf.d/laravel-worker-compiled.conf \
 && chown laravel:laravel /etc/supervisor/conf.d/laravel-worker-compiled.conf \
 && mkdir -p /app/storage \
 && chown -R laravel:laravel /app

# Named volumes for the dev mode take their owner from these paths; missing, they would mount as root.
RUN mkdir -p /cargo /app/node_modules \
 && chown laravel:laravel /cargo /app/node_modules

WORKDIR /app
USER laravel

EXPOSE 8000

SHELL ["/bin/bash", "-c"]

ENV TERM=xterm-256color
ENV IMAGE_VARIANT=rust
ENV RUSTUP_HOME=/usr/local/rustup
ENV CARGO_HOME=/cargo
ENV CARGO_TARGET_DIR=/cargo/target
ENV PATH=/usr/local/cargo/bin:$PATH
ENV ENABLE_QUEUE_WORKER=false
ENV ENABLE_SCHEDULE_WORKER=false

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 CMD ["/scripts/healthcheck.sh"]

ENTRYPOINT ["/scripts/entrypoint.sh"]
