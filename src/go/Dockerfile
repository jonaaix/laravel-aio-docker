FROM alpine:3

RUN addgroup -g 1000 laravel \
 && adduser -D -u 1000 -G laravel -s /bin/bash laravel

RUN apk add --no-cache \
    bash \
    curl \
    ca-certificates \
    tzdata \
    sqlite \
    supervisor

COPY src/shared/scripts/entrypoint-partials/log.sh /scripts/entrypoint-partials/log.sh
COPY src/go/scripts/ /scripts/
COPY src/shared/supervisor/supervisor-header.conf /etc/supervisor/conf.d/supervisor-header.conf
COPY src/go/supervisor/ /etc/supervisor/conf.d/

RUN chmod +x /scripts/entrypoint.sh \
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

ENTRYPOINT ["/scripts/entrypoint.sh"]
