# Laravel for Rust

Runtime image for **[Laravel for Rust](https://laravel.com/rust/docs)** applications. Your application is compiled into a single binary in your own build stage; this image runs it under Supervisor, together with the queue worker and the scheduler when you switch them on. No PHP, no Nginx: the Rust server answers HTTP itself.

## Image tags

| Tag | Contents |
| :--- | :--- |
| `ghcr.io/jonaaix/laravel-aio:1.3-rust` | Debian trixie-slim, Bash, Supervisor, curl, tzdata, git, zip, nano, tree, jq, envsubst, Starship prompt, MySQL/MariaDB, PostgreSQL 18 and SQLite clients |

## Dockerfile

Build the binary with the Rust toolchain on Debian trixie, so it links against the same system libraries as this image. Copy it to `/app/app`, next to the files the application reads at runtime:

```dockerfile
FROM node:24-slim AS assets
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

FROM rust:1-slim-trixie AS binary
WORKDIR /app
COPY . .
RUN cargo build --release

FROM ghcr.io/jonaaix/laravel-aio:1.3-rust
COPY --from=binary /app/target/release/example-app /app/app
COPY --from=assets /app/public /app/public
COPY resources/views /app/resources/views
COPY --chown=laravel:laravel storage /app/storage
```

The binary is named after the package in `Cargo.toml`; replace `example-app` with that name. Laravel for Rust needs Rust 1.99 or later.

## Boot

The entrypoint prints the `LARAVEL RUST AIO` banner and then:

1. Runs `/custom-scripts/before-boot/*.sh`.
2. Checks that `/app/app` exists and `APP_KEY` is set. Without a key the container stops with a hint (`./app key:generate --show`); it cannot write a key into an image.
3. Creates the storage paths and points the Rust server at `0.0.0.0:$HTTP_PORT`.
4. Runs `./app migrate --force` and `./app db:seed --force` when switched on.
5. Starts Supervisor with the web server and the enabled workers, then runs `/custom-scripts/after-boot/*.sh`.

On `SIGTERM` Supervisor stops every process with `SIGTERM`; the Rust server stops accepting connections and gives requests in progress `SERVER_SHUTDOWN_TIMEOUT` (default 20 s) to finish. Keep `stop_grace_period` at 30 s or more.

The application only answers requests for the host in `APP_URL` and its subdomains. Set it to the address the container is reached at.

## Healthcheck

The image reports its health to Docker: every 30 s it calls `/up` on the web server. Any answer below 500 counts as healthy, so apps without an `/up` route are covered too; no answer or a 5xx three times in a row marks the container unhealthy. The first 60 s after start do not count, which leaves time for migrations. Other containers can wait for it with `depends_on: { app: { condition: service_healthy } }`.

## Configuration

| Variable | Default | Description |
| :--- | :--- | :--- |
| `HTTP_PORT` | `8000` | Port the Rust server listens on (sets `SERVER_PORT`). |
| `ENABLE_QUEUE_WORKER` | `false` | Runs `./app queue:work`. Replaces a separate queue container. |
| `ENABLE_SCHEDULE_WORKER` | `false` | Runs `./app schedule:run` at the start of every minute from one long-running process. No cron needed. |
| `PROD_RUN_MIGRATE` | `false` | Runs `./app migrate --force` on boot. |
| `PROD_RUN_DBSEED` | `false` | Runs `./app db:seed --force` on boot. |

All other settings are the application's own `.env` values.
