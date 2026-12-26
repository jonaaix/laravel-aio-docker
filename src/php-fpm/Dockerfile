ARG INPUT_PHP="8.3"
ARG IMAGENAME=php:${INPUT_PHP}-fpm-alpine

FROM ${IMAGENAME}

ARG TARGETARCH

############################################################
###############  GENERAL DEPENDENCIES ######################
############################################################

# Create non-root user with UID 1000 to match host user
RUN addgroup -g 1000 laravel \
 && adduser -D -u 1000 -G laravel -s /bin/sh laravel \
 && addgroup laravel www-data

# Install dependencies including Nginx, Supervisor, Cron, and security tools
RUN apk update && apk add --no-cache \
    bash \
    curl \
    git \
    zip \
    imagemagick \
    poppler-utils \
    tesseract-ocr \
    tesseract-ocr-data-deu \
    tesseract-ocr-data-eng \
    tesseract-ocr-data-fra \
    tesseract-ocr-data-ita \
    tesseract-ocr-data-spa \
    tesseract-ocr-data-pol \
    tesseract-ocr-data-osd \
    mysql-client \
    postgresql18-client \
    sqlite \
    nano \
    tree \
    nodejs \
    npm \
    nginx \
    supervisor \
    ca-certificates \
    tzdata \
    jq \
    gettext

# Install puppeteer PDF tools dependencies
RUN apk update && apk add --no-cache \
      chromium \
      nss \
      freetype \
      harfbuzz \
      ttf-freefont \
      libc6-compat \
      gcompat

ENV PUPPETEER_EXECUTABLE_PATH=/usr/bin/chromium-browser

# Starship prompt for interactive shells (laravel user)
RUN curl --retry 5 --retry-all-errors --retry-delay 3 -fsS -o /tmp/installer.sh https://starship.rs/install.sh && sh /tmp/installer.sh -y -b /usr/local/bin && rm /tmp/installer.sh

# Bun lives outside the persisted home so every container gets the image's version.
RUN apk add --no-cache libstdc++ libgcc \
 && curl --retry 5 --retry-all-errors --retry-delay 3 -fsSL -o /tmp/installer.sh https://bun.sh/install && BUN_INSTALL=/opt/bun bash /tmp/installer.sh && rm /tmp/installer.sh \
 && ln -s /opt/bun/bin/bun /usr/local/bin/bun

RUN mkdir -p /home/laravel/.config \
 && printf '%s\n' \
    'eval "$(starship init bash)"' \
    'export PATH=/home/laravel/.local/bin:/home/laravel/.npm-global/bin:/usr/local/share/container-bin:$PATH' \
    > /home/laravel/.bashrc

COPY src/shared/starship.toml /home/laravel/.config/starship.toml

RUN chown -R laravel:laravel /home/laravel/.bashrc /home/laravel/.config

# PHP Extension installer
ADD https://github.com/mlocati/install-php-extensions/releases/latest/download/install-php-extensions /usr/local/bin/

# Install PHP Extensions (grouped in one layer for optimization)
# ghostscript-fonts comes with imagick; Chromium does not draw its Type1 fonts, which leaves PDFs without text.
RUN chmod +x /usr/local/bin/install-php-extensions && \
    install-php-extensions --install-composer \
    gd bcmath bz2 calendar iconv intl mbstring pcov \
    mysqli pdo_mysql pdo_pgsql soap zip gmp ldap \
    exif memcached redis imap pcntl openssl tokenizer ftp \
    xml ctype json imagick sockets opcache xdebug \
 && apk del ghostscript-fonts

# Configure Nginx
COPY ./src/shared/nginx/nginx.base.conf /etc/nginx/nginx.conf
COPY ./src/shared/nginx/nginx.fpm.conf.template /etc/nginx/http.d/default.conf.template
COPY ./src/shared/nginx/maintenance /etc/nginx/maintenance
# default.conf is rendered from the template at boot (HTTP_PORT); pre-create it writable by the runtime user.
RUN mkdir -p /var/run/nginx /var/lib/nginx/tmp \
 && touch /etc/nginx/http.d/default.conf \
 && chown -R laravel:laravel /var/lib/nginx /var/run/nginx /var/log/nginx /etc/nginx/http.d/default.conf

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

# Make all *.sh files in /scripts executable
RUN find /scripts -type f -name "*.sh" -exec chmod +x {} \;

# Set secure ownership and permissions for Supervisor config directory
RUN chown -R laravel:laravel /etc/supervisor/conf.d \
 && chmod -R 755 /etc/supervisor/conf.d

# Prepare global helper commands
ENV PATH=/usr/local/share/container-bin:${PATH}

RUN mkdir -p /usr/local/share/container-bin \
 && printf '%s\n' \
    '#!/bin/sh' \
    'exec php artisan "$@"' \
    > /usr/local/share/container-bin/pa \
 && chmod +x /usr/local/share/container-bin/pa \
 && printf '%s\n' \
    '#!/bin/sh' \
    'exec ls -lsah "$@"' \
    > /usr/local/share/container-bin/ll \
 && chmod +x /usr/local/share/container-bin/ll

# Set the user to run the container
USER laravel

# Expose the default port Nginx is reachable on. Informational only — the actual
# listen port is configurable at runtime via the HTTP_PORT env var (default 8000).
EXPOSE 8000

# Set Bash as the default shell
SHELL ["/bin/bash", "-c"]

ENV TERM=xterm-256color
ENV IMAGE_VARIANT=fpm
ENV PHP_RUNTIME_CONFIG=fpm
ENV PHP_IDE_CONFIG="serverName=laravel"

# Define the command to run on container start
HEALTHCHECK --interval=30s --timeout=5s --start-period=300s --retries=3 CMD ["/scripts/healthcheck.sh"]

ENTRYPOINT ["/scripts/entrypoint.sh"]
