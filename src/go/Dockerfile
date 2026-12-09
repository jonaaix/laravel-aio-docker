FROM alpine:3

RUN addgroup -g 1000 laravel \
 && adduser -D -u 1000 -G laravel -s /bin/bash laravel

RUN apk add --no-cache \
    bash \
    curl \
    ca-certificates \
    tzdata \
    supervisor \
    git \
    zip \
    nano \
    tree \
    jq \
    gettext-envsubst \
    starship \
    mysql-client \
    postgresql18-client \
    sqlite

RUN mkdir -p /home/laravel/.config \
 && printf '%s\n' 'eval "$(starship init bash)"' > /home/laravel/.bashrc
COPY src/shared/starship.toml /home/laravel/.config/starship.toml
RUN chown -R laravel:laravel /home/laravel/.bashrc /home/laravel/.config

COPY src/shared/scripts/entrypoint-partials/log.sh /scripts/entrypoint-partials/log.sh
COPY src/compiled-runtime/scripts/ /scripts/
COPY src/shared/scripts/healthcheck.sh /scripts/healthcheck.sh
COPY src/go/banner.txt /scripts/banner.txt
COPY src/shared/supervisor/supervisor-header.conf /etc/supervisor/conf.d/supervisor-header.conf
COPY src/compiled-runtime/supervisor/ /etc/supervisor/conf.d/
COPY src/go/supervisor/ /etc/supervisor/conf.d/

RUN chmod +x /scripts/entrypoint.sh /scripts/healthcheck.sh \
 && touch /etc/supervisor/conf.d/laravel-worker-compiled.conf \
 && chown laravel:laravel /etc/supervisor/conf.d/laravel-worker-compiled.conf \
 && mkdir -p /app/storage \
 && chown -R laravel:laravel /app

WORKDIR /app
USER laravel

EXPOSE 8000

SHELL ["/bin/bash", "-c"]

ENV TERM=xterm-256color
ENV IMAGE_VARIANT=go
ENV ENABLE_QUEUE_WORKER=false
ENV ENABLE_SCHEDULE_WORKER=false

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 CMD ["/scripts/healthcheck.sh"]

ENTRYPOINT ["/scripts/entrypoint.sh"]
