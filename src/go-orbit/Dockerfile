ARG GO_VERSION=1
ARG NODE_VERSION=lts

FROM golang:${GO_VERSION}-trixie AS go-toolchain
RUN for attempt in 1 2 3 4 5; do \
      CGO_ENABLED=0 GOBIN=/out go install github.com/air-verse/air@latest && break; \
      sleep 3; \
    done \
 && test -x /out/air

FROM node:${NODE_VERSION}-trixie-slim AS node-runtime

FROM debian:trixie-slim

ENV DEBIAN_FRONTEND=noninteractive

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
      psmisc \
      lsof \
      git \
      openssh-client \
      sudo \
      zip \
      unzip \
      nano \
      tree \
      jq \
      gettext-base \
      default-mysql-client \
      sqlite3 \
      chromium \
      fonts-liberation \
      fonts-freefont-ttf \
 && mkdir -p /opt/google/chrome \
 && ln -s /usr/bin/chromium /opt/google/chrome/chrome \
 && rm -rf /var/lib/apt/lists/*

RUN echo 'laravel ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/laravel \
 && chmod 0440 /etc/sudoers.d/laravel

COPY --from=go-toolchain /usr/local/go /usr/local/go
COPY --from=go-toolchain /out/air /usr/local/bin/air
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

# Orbit's server runs on Bun; it lives outside the persisted home so every container gets the image's version.
RUN curl --retry 5 --retry-all-errors --retry-delay 3 -fsSL -o /tmp/installer.sh https://bun.sh/install && BUN_INSTALL=/opt/bun bash /tmp/installer.sh && rm /tmp/installer.sh \
 && ln -s /opt/bun/bin/bun /usr/local/bin/bun

RUN mkdir -p /home/laravel/.config \
 && printf '%s\n' \
    'eval "$(starship init bash)"' \
    'export PATH=/home/laravel/.local/bin:/opt/npm-global/bin:/usr/local/share/container-bin:/usr/local/go/bin:/go/bin:$PATH' \
    > /home/laravel/.bashrc
COPY src/shared/starship.toml /home/laravel/.config/starship.toml

COPY src/shared/scripts/entrypoint-partials/log.sh src/shared/scripts/entrypoint-partials/claude.sh /scripts/entrypoint-partials/
COPY src/compiled-runtime/scripts/ /scripts/
COPY src/shared/scripts/healthcheck.sh /scripts/healthcheck.sh
COPY src/php-fpm-claude/merge-settings.js src/php-fpm-claude/merge-mcp-servers.js /scripts/
COPY src/go-orbit/banner.txt /scripts/banner.txt
COPY src/shared/supervisor/supervisor-header.conf src/shared/supervisor/playwright-mcp.conf /etc/supervisor/conf.d/
COPY src/php-fpm-orbit/agent-chat.conf /etc/supervisor/conf.d/agent-chat.conf
COPY src/compiled-runtime/supervisor/ /etc/supervisor/conf.d/
COPY src/go/scripts/ /scripts/
COPY src/go/supervisor/ /etc/supervisor/conf.d/

# Agents reach for the Playwright CLI by habit; in here it cannot start a browser, so these names point them to the MCP tools.
COPY src/shared/container-bin/playwright-guard /usr/local/share/container-bin/playwright-cli
COPY src/php-fpm-orbit/container-bin/orbit-link /usr/local/share/container-bin/orbit-link

RUN chmod +x /scripts/entrypoint.sh /scripts/healthcheck.sh /usr/local/share/container-bin/* \
 && ln -s playwright-cli /usr/local/share/container-bin/playwright \
 && touch /etc/supervisor/conf.d/laravel-worker-compiled.conf \
 && chown laravel:laravel /etc/supervisor/conf.d/laravel-worker-compiled.conf

# Named volumes take their owner from these paths; missing, they would mount as root.
RUN mkdir -p /app/storage /app/node_modules /go /home/laravel/.claude /home/laravel/.local/bin /opt/npm-global /opt/claude-defaults \
 && chown -R laravel:laravel /app /go /home/laravel /opt/npm-global /opt/claude-defaults

WORKDIR /app
USER laravel

SHELL ["/bin/bash", "-c"]

# npm-global and claude-defaults live under /opt: a volume on /home/laravel is filled from the image only once.
ENV HOME=/home/laravel
ENV SHELL=/bin/bash
ENV TERM=xterm-256color
ENV IMAGE_VARIANT=go-orbit
ENV IMAGE_ORBIT=1
ENV ORBIT_BUN=/opt/bun/bin/bun
ENV NPM_CONFIG_PREFIX=/opt/npm-global
ENV PUPPETEER_EXECUTABLE_PATH=/opt/google/chrome/chrome
ENV PUPPETEER_SKIP_DOWNLOAD=true
ENV GOPATH=/go
ENV GOCACHE=/go/cache
ENV CGO_ENABLED=0
ENV PATH=/home/laravel/.local/bin:/opt/npm-global/bin:/usr/local/share/container-bin:/usr/local/go/bin:/go/bin:$PATH
ENV ENABLE_QUEUE_WORKER=false
ENV ENABLE_SCHEDULE_WORKER=false
ENV ENABLE_REVERB_SERVER=false
ENV ENABLE_AGENT_CHAT=false

# OpenCode runs from its own copy of the binary; npm leaves every CPU and libc variant beside it, about 270 MB each.
ARG CACHEBUST_NPM_GLOBAL=initial
RUN --mount=type=tmpfs,target=/tmp/npm-cache \
    echo "npm-global cache key: ${CACHEBUST_NPM_GLOBAL}" \
 && npm install -g @playwright/mcp@latest @upstash/context7-mcp@latest @openai/codex@latest @opencode/cli@latest --cache /tmp/npm-cache \
 && rm -r /opt/npm-global/lib/node_modules/@opencode/cli/node_modules/@opencode \
 && opencode --version

# The public image carries only the starter; it fetches the encrypted chat into the home directory and keeps it updated.
COPY --chown=laravel:laravel src/php-fpm-orbit/starter/ /opt/agent-chat/

RUN curl --retry 5 --retry-all-errors --retry-delay 3 -fsSL -o /tmp/installer.sh https://claude.ai/install.sh && bash /tmp/installer.sh && rm /tmp/installer.sh

# Playwright runs as one shared HTTP server, so parallel agents get their own browser context. It answers only to the
# name `localhost`, not to 127.0.0.1.
RUN claude mcp add --transport http --scope user playwright http://localhost:9223/mcp \
 && claude mcp add --transport stdio --scope user context7 -- npx -y @upstash/context7-mcp

COPY --chown=laravel:laravel src/shared/claude-defaults/ /opt/claude-defaults/
COPY --chown=laravel:laravel src/php-fpm-claude/claude-defaults/ /opt/claude-defaults/
COPY --chown=laravel:laravel src/go-orbit/claude-defaults/ /opt/claude-defaults/
RUN cp /home/laravel/.claude.json /opt/claude-defaults/.claude.json

EXPOSE 8000 3000 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=300s --retries=3 CMD ["/scripts/healthcheck.sh"]

ENTRYPOINT ["/scripts/entrypoint.sh"]
