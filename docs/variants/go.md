# Laravel for Go

Runtime image for **[Laravel for Go](https://laravel.com/go/docs)** applications. In production your application is compiled into a single binary in your own build stage; this image runs it under Supervisor, together with the queue worker and the scheduler when you switch them on. No PHP, no Nginx: the Go server answers HTTP itself. Locally the same image runs your mounted source with live reload, see [Development mode](#development-mode).

## Image tags

| Tag | Contents |
| :--- | :--- |
| `ghcr.io/jonaaix/laravel-aio:1.3-go` | Alpine, Go 1.27, air, Node.js and npm, Bash, Supervisor, curl, tzdata, git, zip, nano, tree, jq, envsubst, Starship prompt, MySQL/MariaDB, PostgreSQL 18 and SQLite clients |

## Dockerfile

Build the binary with the Go toolchain, then copy it to `/app/app`:

```dockerfile
FROM golang:1.27-alpine AS binary
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/app .

FROM ghcr.io/jonaaix/laravel-aio:1.3-go
COPY --from=binary /out/app /app/app
COPY --chown=laravel:laravel storage /app/storage
```

## Development mode

With `ENV_DEV: true` the image runs the project mounted at `/app` instead of `/app/app`. [air](https://github.com/air-verse/air) builds and restarts the web server and the enabled workers whenever a watched file changes.

```yaml
volumes:
  go_cache:
  node_modules:

services:
  app:
    image: ghcr.io/jonaaix/laravel-aio:1.3-go
    stop_grace_period: 30s
    volumes:
      - ./:/app:rw
      - go_cache:/go # module and build cache
      - node_modules:/app/node_modules # Linux binaries, not the host's
    environment:
      ENV_DEV: true
      DEV_NPM_RUN_DEV: true
      ENABLE_QUEUE_WORKER: true
    ports:
      - "8000:8000" # go server
      - "5173:5173" # vite
```

What changes in development mode:

- `/app/go.mod` must exist instead of `/app/app`. `APP_KEY` may come from the project's `.env`.
- `go mod download` and one `go build` run before the processes start, so they do not download and compile everything in parallel. A build error does not stop the container.
- `npm install` runs when `node_modules` is empty, or on every start with `DEV_FORCE_NPM_INSTALL`.
- Migrations and seeders do not run on boot. Run them yourself: `docker compose exec app go run . migrate`.
- Web server: `air`. Queue worker: `air -tmp_dir storage/framework/air-queue -build.args_bin queue:work`. Scheduler: the same with `air-schedule` and `schedule:work`. Reverb: the same with `air-reverb` and `reverb:start`.
- `DEV_NPM_RUN_DEV` runs `npm run dev:vite -- --host`. Vite listens on port 5173 unless your `vite.config` sets another.

The project brings:

- An `.air.toml`, as in the Laravel for Go starter. Its `tmp_dir` belongs to the web server; the workers use their own.
- A `dev:vite` script in `package.json`. The `dev` script of the starter also starts the server and the queue, which Supervisor already runs.
- A `name` in `package.json`. Without it npm writes `app` into the lockfile.
- The `.env` in the project, read by the application itself. Don't pass it as `env_file`: only then do changes apply live, and air restarts on them.

## Boot

The entrypoint prints the `LARAVEL GO AIO` banner and then:

1. Runs `/custom-scripts/before-boot/*.sh`.
2. Checks that `/app/app` exists and `APP_KEY` is set. Without a key the container stops with a hint (`./app key:generate --show`); it cannot write a key into an image.
3. Creates the storage paths and points the Go server at `0.0.0.0:$HTTP_PORT`.
4. Runs `./app migrate --force` and `./app db:seed --force` when switched on.
5. Starts Supervisor with the web server and the enabled workers, then runs `/custom-scripts/after-boot/*.sh`.

On `SIGTERM` Supervisor stops every process with `SIGTERM`; the Go server finishes requests in progress first. Keep `stop_grace_period` at 30 s or more.

## WebSockets

`ENABLE_REVERB_SERVER` starts the framework's Reverb server next to the web server. The app needs `REVERB_APP_ID`, `REVERB_APP_KEY` and `REVERB_APP_SECRET`, otherwise the server exits with an error and Supervisor keeps restarting it. Publish port 8080, and enable the queue worker: broadcasts go through the queue by default. It runs as a single process, so use it for one server only; see the framework's [WebSockets guide](https://laravel.com/go/docs/websockets).

## Healthcheck

The image reports its health to Docker: every 30 s it calls `/up` on the web server. Any answer below 500 counts as healthy, so apps without an `/up` route are covered too; no answer or a 5xx three times in a row marks the container unhealthy. The first 60 s after start do not count, which leaves time for migrations. Other containers can wait for it with `depends_on: { app: { condition: service_healthy } }`.

## Configuration

| Variable | Default | Description |
| :--- | :--- | :--- |
| `HTTP_PORT` | `8000` | Port the Go server listens on (sets `SERVER_PORT`). |
| `ENABLE_QUEUE_WORKER` | `false` | Runs `./app queue:work`. Replaces a separate queue container. |
| `ENABLE_SCHEDULE_WORKER` | `false` | Runs `./app schedule:work`. |
| `ENABLE_REVERB_SERVER` | `false` | Runs `./app reverb:start`, the WebSocket server. It listens on port 8080 unless the app sets `REVERB_SERVER_PORT`. |
| `PROD_RUN_MIGRATE` | `false` | Runs `./app migrate --force` on boot. |
| `PROD_RUN_DBSEED` | `false` | Runs `./app db:seed --force` on boot. |
| `ENV_DEV` | `false` | Runs the mounted source with live reload, see [Development mode](#development-mode). |
| `DEV_NPM_RUN_DEV` | `false` | Runs the Vite dev server (`npm run dev:vite -- --host`). Development mode only. |
| `DEV_FORCE_NPM_INSTALL` | `false` | Runs `npm install` on every start. Development mode only. |

All other settings are the application's own `.env` values.
