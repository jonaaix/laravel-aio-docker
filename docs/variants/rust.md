# Laravel for Rust

Runtime image for **[Laravel for Rust](https://laravel.com/rust/docs)** applications. In production your application is compiled into a single binary in your own build stage; this image runs it under Supervisor, together with the queue worker and the scheduler when you switch them on. No PHP, no Nginx: the Rust server answers HTTP itself. Locally the same image runs your mounted source with live reload, see [Development mode](#development-mode).

## Image tags

| Tag | Contents |
| :--- | :--- |
| `ghcr.io/jonaaix/laravel-aio:1.3-rust` | Debian trixie-slim, Rust (stable), gcc, Node.js 24 and npm, Bash, Supervisor, curl, tzdata, git, zip, nano, tree, jq, envsubst, Starship prompt, MySQL/MariaDB, PostgreSQL 18 and SQLite clients |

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

## Development mode

With `ENV_DEV: true` the image runs the project mounted at `/app` instead of `/app/app`. The starter's own scripts rebuild and restart the web server and the queue worker whenever a watched file changes.

```yaml
volumes:
  cargo_cache:
  node_modules:

services:
  app:
    image: ghcr.io/jonaaix/laravel-aio:1.3-rust
    stop_grace_period: 30s
    volumes:
      - ./:/app:rw
      - cargo_cache:/cargo # crates and build output
      - node_modules:/app/node_modules # Linux binaries, not the host's
    environment:
      ENV_DEV: true
      DEV_NPM_RUN_DEV: true
      ENABLE_QUEUE_WORKER: true
    ports:
      - "8000:8000" # rust server
      - "5173:5173" # vite
```

What changes in development mode:

- `/app/Cargo.toml` must exist instead of `/app/app`. `APP_KEY` may come from the project's `.env`.
- `cargo fetch` runs once before the processes start.
- `npm install` runs when `node_modules` is empty, or on every start with `DEV_FORCE_NPM_INSTALL`.
- Builds go to `/cargo/target`, not to the project's `target/`, so they never mix with builds on the host.
- Migrations and seeders do not run on boot. Run them yourself: `docker compose exec app cargo run -- migrate`.
- Web server: `npm run dev:server`. Queue worker: `npm run dev:queue`. Scheduler: `cargo run -- schedule:run` at the start of every minute.
- `DEV_NPM_RUN_DEV` runs `npm run dev:vite -- --host`. Vite listens on port 5173 unless your `vite.config` sets another.
- The first build takes a few minutes; the healthcheck reports the container unhealthy until the server answers.

The project brings the `dev:server`, `dev:queue` and `dev:vite` scripts of the Laravel for Rust starter. Its `dev` script also starts the server and the queue, which Supervisor already runs. Keep the `.env` in the project, read by the application itself; don't pass it as `env_file`.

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
| `ENV_DEV` | `false` | Runs the mounted source with live reload, see [Development mode](#development-mode). |
| `DEV_NPM_RUN_DEV` | `false` | Runs the Vite dev server (`npm run dev:vite -- --host`). Development mode only. |
| `DEV_FORCE_NPM_INSTALL` | `false` | Runs `npm install` on every start. Development mode only. |

All other settings are the application's own `.env` values.
