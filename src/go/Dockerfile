ARG GO_VERSION=1.27
ARG AIR_VERSION=v1.67.4

FROM golang:${GO_VERSION}-alpine AS go-toolchain
ARG AIR_VERSION
RUN for attempt in 1 2 3 4 5; do \
      CGO_ENABLED=0 GOBIN=/out go install github.com/air-verse/air@${AIR_VERSION} && break; \
      sleep 3; \
    done \
 && test -x /out/air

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
    sqlite \
    nodejs \
    npm

COPY --from=go-toolchain /usr/local/go /usr/local/go
COPY --from=go-toolchain /out/air /usr/local/bin/air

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
COPY src/go/scripts/ /scripts/
COPY src/go/supervisor/ /etc/supervisor/conf.d/

RUN chmod +x /scripts/entrypoint.sh /scripts/healthcheck.sh \
 && touch /etc/supervisor/conf.d/laravel-worker-compiled.conf \
 && chown laravel:laravel /etc/supervisor/conf.d/laravel-worker-compiled.conf \
 && mkdir -p /app/storage \
 && chown -R laravel:laravel /app

# Named volumes for the dev mode take their owner from these paths; missing, they would mount as root.
RUN mkdir -p /go /app/node_modules \
 && chown laravel:laravel /go /app/node_modules

WORKDIR /app
USER laravel

EXPOSE 8000 8080

SHELL ["/bin/bash", "-c"]

ENV TERM=xterm-256color
ENV IMAGE_VARIANT=go
ENV GOPATH=/go
ENV GOCACHE=/go/cache
ENV CGO_ENABLED=0
ENV PATH=/usr/local/go/bin:/go/bin:$PATH
ENV ENABLE_QUEUE_WORKER=false
ENV ENABLE_SCHEDULE_WORKER=false
ENV ENABLE_REVERB_SERVER=false

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 CMD ["/scripts/healthcheck.sh"]

ENTRYPOINT ["/scripts/entrypoint.sh"]
