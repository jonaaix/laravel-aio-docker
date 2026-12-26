ARG INPUT_PHP="8.5"
ARG IMAGENAME=php:${INPUT_PHP}-fpm

FROM ${IMAGENAME}

ARG TARGETARCH

ENV DEBIAN_FRONTEND=noninteractive

############################################################
###############  GENERAL DEPENDENCIES ######################
############################################################

# Install shell tools
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bash \
      curl \
      git \
      openssh-client \
      zip \
      unzip \
      imagemagick \
      poppler-utils \
      tesseract-ocr \
      tesseract-ocr-deu \
      tesseract-ocr-eng \
      tesseract-ocr-fra \
      tesseract-ocr-ita \
      tesseract-ocr-spa \
      tesseract-ocr-pol \
      tesseract-ocr-osd \
      default-mysql-client \
      sqlite3 \
      nano \
      tree \
      nginx \
      supervisor \
      ca-certificates \
      tzdata \
      jq \
      sudo \
      gnupg \
      procps \
      psmisc \
      lsof \
      pandoc \
      gettext-base \
 && rm -rf /var/lib/apt/lists/*

# PostgreSQL 18 client from PGDG (Debian's own postgresql-client is 17, which
# mismatches PG18 servers: "pg_dump: server version mismatch")
RUN install -d /usr/share/postgresql-common/pgdg \
 && curl --retry 5 --retry-all-errors --retry-delay 3 -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc \
      -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc \
 && echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt $(. /etc/os-release && echo $VERSION_CODENAME)-pgdg main" \
      > /etc/apt/sources.list.d/pgdg.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends postgresql-client-18 \
 && rm -rf /var/lib/apt/lists/*

# MySQL Shell from Oracle's generic tarball: their trixie APT repo ships amd64 only
ARG MYSQL_SHELL_VERSION=9.7.0
RUN case "${TARGETARCH}" in amd64) arch=x86-64bit ;; arm64) arch=arm-64bit ;; *) echo "unsupported arch ${TARGETARCH}" && exit 1 ;; esac \
 && curl --retry 5 --retry-all-errors --retry-delay 3 -fsSL \
      -o /tmp/mysql-shell.tar.gz \
      "https://cdn.mysql.com/Downloads/MySQL-Shell/mysql-shell-${MYSQL_SHELL_VERSION}-linux-glibc2.28-${arch}.tar.gz" \
 && mkdir -p /opt/mysql-shell \
 && tar -xzf /tmp/mysql-shell.tar.gz -C /opt/mysql-shell --strip-components=1 \
 && rm /tmp/mysql-shell.tar.gz \
 && ln -s /opt/mysql-shell/bin/mysqlsh /usr/local/bin/mysqlsh

# mysqlsh forces LC_ALL=en_US.UTF-8 on startup and warns when that locale is missing
RUN apt-get update \
 && apt-get install -y --no-install-recommends locales \
 && sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen \
 && locale-gen \
 && rm -rf /var/lib/apt/lists/*

# Node.js via NodeSource (Debian's apt nodejs is outdated)
RUN curl --retry 5 --retry-all-errors --retry-delay 3 -fsSL -o /tmp/installer.sh https://deb.nodesource.com/setup_22.x && bash /tmp/installer.sh && rm /tmp/installer.sh \
 && apt-get install -y --no-install-recommends nodejs \
 && rm -rf /var/lib/apt/lists/*

RUN curl --retry 5 --retry-all-errors --retry-delay 3 -fsS -o /tmp/installer.sh https://starship.rs/install.sh && sh /tmp/installer.sh -y -b /usr/local/bin && rm /tmp/installer.sh

# Bun lives outside the persisted home so every container gets the image's version.
RUN curl --retry 5 --retry-all-errors --retry-delay 3 -fsSL -o /tmp/installer.sh https://bun.sh/install && BUN_INSTALL=/opt/bun bash /tmp/installer.sh && rm /tmp/installer.sh \
 && ln -s /opt/bun/bin/bun /usr/local/bin/bun

# Create non-root user with UID 1000 to match host user
RUN groupadd -g 1000 laravel \
 && useradd -m -u 1000 -g laravel -s /bin/bash laravel \
 && usermod -aG www-data laravel

RUN mkdir -p /home/laravel/.config \
 && printf '%s\n' \
    'eval "$(starship init bash)"' \
    'export PATH=/home/laravel/.local/bin:/opt/npm-global/bin:/usr/local/share/container-bin:$PATH' \
    > /home/laravel/.bashrc

COPY src/shared/starship.toml /home/laravel/.config/starship.toml

RUN chown -R laravel:laravel /home/laravel

# Set Bash as the default shell
SHELL ["/bin/bash", "-c"]

RUN echo 'laravel ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/laravel \
 && chmod 0440 /etc/sudoers.d/laravel

# Headless browser deps + Google Chrome (amd64). On arm64 Playwright installs its own browsers.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      fonts-liberation \
      fonts-freefont-ttf \
      libnss3 \
      libatk-bridge2.0-0 \
      libatk1.0-0 \
      libcups2 \
      libxcomposite1 \
      libxdamage1 \
      libxfixes3 \
      libxrandr2 \
      libxkbcommon0 \
      libdrm2 \
      libgbm1 \
      libasound2 \
      libpango-1.0-0 \
      libcairo2 \
 && apt-get install -y --no-install-recommends chromium \
 && mkdir -p /opt/google/chrome \
 && ln -sf /usr/bin/chromium /opt/google/chrome/chrome \
 && rm -rf /var/lib/apt/lists/*

ENV PUPPETEER_EXECUTABLE_PATH=/opt/google/chrome/chrome
ENV PUPPETEER_SKIP_CHROMIUM_DOWNLOAD=true

# PHP Extension installer
ADD https://github.com/mlocati/install-php-extensions/releases/latest/download/install-php-extensions /usr/local/bin/

# Install PHP Extensions (grouped in one layer for optimization)
RUN chmod +x /usr/local/bin/install-php-extensions && \
    install-php-extensions --install-composer \
    gd bcmath bz2 calendar iconv intl mbstring pcov \
    mysqli pdo_mysql pdo_pgsql soap zip gmp ldap \
    exif memcached redis imap pcntl openssl tokenizer ftp \
    xml ctype json imagick sockets opcache xdebug

# Configure Nginx. Shared base conf references /etc/nginx/http.d (Alpine); symlink it to Debian's conf.d.
RUN rm -f /etc/nginx/sites-enabled/default /etc/nginx/sites-available/default \
 && mkdir -p /etc/nginx/conf.d \
 && ln -sfn /etc/nginx/conf.d /etc/nginx/http.d
COPY ./src/shared/nginx/nginx.base.conf /etc/nginx/nginx.conf
COPY ./src/shared/nginx/nginx.fpm.conf.template /etc/nginx/conf.d/default.conf.template
COPY ./src/shared/nginx/maintenance /etc/nginx/maintenance
# Pre-create nginx's compiled default temp dirs (Debian: /var/lib/nginx/body etc.) so they
# are owned by the laravel worker. Otherwise nginx creates them at runtime with a foreign
# owner and spooling a large request body fails with EACCES -> HTTP 500. Mode 0700 keeps the
# spooled bodies readable only by the worker.
RUN mkdir -p /var/run/nginx /var/lib/nginx/tmp \
      /var/lib/nginx/body /var/lib/nginx/proxy /var/lib/nginx/fastcgi \
      /var/lib/nginx/scgi /var/lib/nginx/uwsgi \
 && touch /etc/nginx/conf.d/default.conf \
 && chown -R laravel:laravel /var/lib/nginx /var/run/nginx /var/log/nginx /etc/nginx/conf.d/default.conf \
 && chmod 700 /var/lib/nginx/body /var/lib/nginx/proxy /var/lib/nginx/fastcgi \
      /var/lib/nginx/scgi /var/lib/nginx/uwsgi

# Configure Supervisor. Add your Supervisor configuration files here.
COPY ./src/shared/supervisor/ /tmp/supervisor/
RUN mkdir -p /etc/supervisor/conf.d/ && cp -n /tmp/supervisor/* /etc/supervisor/conf.d/ && rm -r /tmp/supervisor/

# Download and install Supercronic
RUN curl --retry 5 --retry-all-errors --retry-delay 3 -sSL -o /usr/local/bin/supercronic https://github.com/aptible/supercronic/releases/latest/download/supercronic-linux-${TARGETARCH} \
 && chmod +x /usr/local/bin/supercronic
# Configure Cron Jobs (if needed). You can add cron jobs by creating a crontab file and mounting it into the container.
COPY ./src/shared/laravel-cron /etc/supercronic.txt
RUN chown 1000:1000 /etc/supercronic.txt

# Copy custom php.ini configuration
COPY ./src/shared/php.ini /usr/local/etc/php/
COPY ./src/shared/php-fpm/www.conf.template /usr/local/etc/php-fpm.d/zz-pool-tuning.conf.template
RUN touch /usr/local/etc/php-fpm.d/zz-pool-tuning.conf \
 && chown laravel:laravel /usr/local/etc/php-fpm.d/zz-pool-tuning.conf

# Yes, different path for xdebug config, disabled by default
COPY ./src/shared/xdebug.ini /usr/local/etc/php/conf.d/xdebug.ini.disabled
# Remove xdebug ini file from extension installer
RUN rm /usr/local/etc/php/conf.d/xx-php-ext-xdebug.ini

# Set up the application working directory
WORKDIR /app
RUN mkdir -p /app/node_modules && chown laravel:laravel /app/node_modules

# Copy entire scripts folder into container
COPY ./src/shared/scripts /scripts

RUN find /scripts -type f -name "*.sh" -exec chmod +x {} \;

# Set secure ownership and permissions for Supervisor config directory
RUN chown -R laravel:laravel /etc/supervisor/conf.d \
 && chmod -R 755 /etc/supervisor/conf.d

# Prepare global helper commands
ENV PATH=/usr/local/share/container-bin:${PATH}

RUN mkdir -p /usr/local/share/container-bin \
 && chown -R laravel:laravel /usr/local/share/container-bin

RUN printf '%s\n' \
    '#!/bin/sh' \
    'exec php artisan "$@"' \
    > /usr/local/share/container-bin/pa \
 && chmod +x /usr/local/share/container-bin/pa \
 && printf '%s\n' \
    '#!/bin/sh' \
    'exec ls -lsah "$@"' \
    > /usr/local/share/container-bin/ll \
 && chmod +x /usr/local/share/container-bin/ll

# Agents reach for the Playwright CLI by habit; in here it cannot start a browser, so these names point them to the MCP tools.
COPY ./src/shared/container-bin/playwright-guard /usr/local/share/container-bin/playwright-cli
RUN chmod +x /usr/local/share/container-bin/playwright-cli \
 && ln -sf playwright-cli /usr/local/share/container-bin/playwright

# Prepare environment for Claude
ENV HOME=/home/laravel
ENV SHELL=/bin/bash
ENV TERM=xterm-256color
# npm-global and claude-defaults live under /opt, OUTSIDE the persisted /home/laravel
# volume. A named volume on /home/laravel is seeded from the image only once (on first
# creation) and then frozen, so anything the image ships under /home/laravel/ is shadowed
# by the stale volume forever. Keeping the image-owned MCP binaries and config defaults in
# /opt means they always reflect the current image on every container recreate.
ENV NPM_CONFIG_PREFIX=/opt/npm-global
ENV PATH=/home/laravel/.local/bin:/opt/npm-global/bin:${PATH}

RUN mkdir -p /home/laravel/.claude /home/laravel/.local/bin /opt/npm-global /opt/claude-defaults \
 && chown -R laravel:laravel /home/laravel /opt/npm-global /opt/claude-defaults

# Install Claude for laravel user which runs the container
USER laravel

# Install MCP servers + claude-threads + the Codex CLI globally (as laravel, into the
# laravel-owned NPM_CONFIG_PREFIX).
# Default: the official claude-threads npm release. The fpm-claude-beta variant sets
# CLAUDE_THREADS_BETA=1 to install claude-threads from the feature branch instead (see below).
ARG CACHEBUST_NPM_GLOBAL=initial
ARG CLAUDE_THREADS_BETA=
RUN --mount=type=tmpfs,target=/tmp/npm-cache \
    export NPM_CONFIG_CACHE=/tmp/npm-cache \
 && echo "npm-global cache key: ${CACHEBUST_NPM_GLOBAL}" \
 && npm install -g @playwright/mcp@latest @upstash/context7-mcp@latest @openai/codex@latest \
 && if [ -z "$CLAUDE_THREADS_BETA" ]; then npm install -g claude-threads@latest; fi

# BETA variant (CLAUDE_THREADS_BETA=1): build claude-threads from the in-repo fork
# (src/claude-threads) with bun into a self-contained node bundle, link it globally via npm,
# and add the opencode CLI the fork integrates with. The package version is pinned to
# 999.0.0 before building, so claude-threads' own auto-updater always sees the npm release
# as older and never replaces this build with `npm i -g` — no user-config changes needed,
# and switching back to the plain fpm-claude image cleanly leaves the beta. Busts on
# CACHEBUST_NPM_GLOBAL so every build refreshes opencode. The source is copied for both
# variants (Docker has no conditional COPY); the official fpm-claude image never builds it.
COPY --chown=laravel:laravel ./src/claude-threads /tmp/claude-threads-src
RUN --mount=type=tmpfs,target=/tmp/npm-cache \
    if [ -n "$CLAUDE_THREADS_BETA" ]; then \
      echo "claude-threads beta cache key: ${CACHEBUST_NPM_GLOBAL}" \
   && curl --retry 5 --retry-all-errors --retry-delay 3 -fsSL -o /tmp/installer.sh https://bun.sh/install && bash /tmp/installer.sh && rm /tmp/installer.sh \
   && cd /tmp/claude-threads-src \
   && node -e "const f='package.json',fs=require('fs');const p=JSON.parse(fs.readFileSync(f));p.version='999.0.0';fs.writeFileSync(f,JSON.stringify(p,null,2))" \
   && export PATH="$HOME/.bun/bin:$PATH" HUSKY=0 NPM_CONFIG_CACHE=/tmp/npm-cache BUN_INSTALL_CACHE_DIR=/tmp/npm-cache/bun \
   && bun install \
   && bun run build \
   && npm pack --ignore-scripts \
   && npm install -g --ignore-scripts /tmp/claude-threads-src/claude-threads-*.tgz \
   && npm install -g opencode-ai@latest \
   && cd /; \
    fi; \
    rm -rf /tmp/claude-threads-src

# Marks this as the beta build (empty for the official fpm-claude image). The entrypoint
# banner reads it to print "LARAVEL AIO BETA".
ENV IMAGE_BETA=${CLAUDE_THREADS_BETA}

RUN curl --retry 5 --retry-all-errors --retry-delay 3 -fsSL -o /tmp/installer.sh https://claude.ai/install.sh && bash /tmp/installer.sh && rm /tmp/installer.sh

# Register MCP servers globally for all projects. Playwright talks HTTP to the shared
# daemon supervisord brings up at boot (see src/shared/supervisor/playwright-mcp.conf):
# stdio would spawn one browser per Claude session and force every subagent in that
# session to share a single browser context, so parallel browser_navigate / click /
# screenshot calls raced. Over HTTP the MCP hands each connected client its own context
# by default, isolating parallel subagents. context7 stays on stdio — a doc lookup
# server holds no cross-call state, so per-session stdio is fine.
#
# The URL must say `localhost`, not `127.0.0.1`: the MCP's DNS-rebinding guard matches the
# Host header against the literal name `localhost:<port>` and answers anything else with
# `403 Access is only allowed at localhost:9223` — even the loopback IP it is bound to.
RUN claude mcp add --transport http --scope user playwright http://localhost:9223/mcp \
 && claude mcp add --transport stdio --scope user context7 -- npx -y @upstash/context7-mcp

# Store Claude default config in /opt (source of truth). CLAUDE.md is recomposed into
# ~/.claude every boot; settings.json is seeded once and afterwards only merged
# (required keys enforced, user customizations preserved — see merge-settings.js).
# Shared prompt fragments (chat bridge, non-tech mode) are composed in by the entrypoint.
COPY --chown=laravel:laravel ./src/shared/claude-defaults/ /opt/claude-defaults/
COPY --chown=laravel:laravel ./src/php-fpm-claude/claude-defaults/ /opt/claude-defaults/
RUN cp /opt/claude-defaults/settings.json /home/laravel/.claude/settings.json \
 && cp /opt/claude-defaults/CLAUDE.md /home/laravel/.claude/CLAUDE.md \
 && cp /home/laravel/.claude.json /opt/claude-defaults/.claude.json

# Copy settings and MCP merge scripts
COPY ./src/php-fpm-claude/merge-settings.js /scripts/merge-settings.js
COPY ./src/php-fpm-claude/merge-mcp-servers.js /scripts/merge-mcp-servers.js

# Expose the default port Nginx is reachable on. Informational only — the actual
# listen port is configurable at runtime via the HTTP_PORT env var (default 8000).
EXPOSE 8000

ENV IMAGE_VARIANT=fpm-claude
ENV PHP_RUNTIME_CONFIG=fpm
ENV PHP_IDE_CONFIG="serverName=laravel"

# Define the command to run on container start
HEALTHCHECK --interval=30s --timeout=5s --start-period=300s --retries=3 CMD ["/scripts/healthcheck.sh"]

ENTRYPOINT ["/scripts/entrypoint.sh"]
