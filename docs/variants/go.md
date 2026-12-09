# Laravel for Go

Runtime image for **[Laravel for Go](https://laravel.com/go/docs)** applications. Your application is compiled into a single binary in your own build stage; this image runs it under Supervisor, together with the queue worker and the scheduler when you switch them on. No PHP, no Nginx: the Go server answers HTTP itself.

## Image tags

| Tag | Contents |
| :--- | :--- |
| `ghcr.io/jonaaix/laravel-aio:1.3-go` | Alpine, Bash, Supervisor, curl, tzdata, git, zip, nano, tree, jq, envsubst, Starship prompt, MySQL/MariaDB, PostgreSQL 18 and SQLite clients |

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

## Boot

The entrypoint prints the `LARAVEL GO AIO` banner and then:

1. Runs `/custom-scripts/before-boot/*.sh`.
2. Checks that `/app/app` exists and `APP_KEY` is set. Without a key the container stops with a hint (`./app key:generate --show`); it cannot write a key into an image.
3. Creates the storage paths and points the Go server at `0.0.0.0:$HTTP_PORT`.
4. Runs `./app migrate --force` and `./app db:seed --force` when switched on.
5. Starts Supervisor with the web server and the enabled workers, then runs `/custom-scripts/after-boot/*.sh`.

On `SIGTERM` Supervisor stops every process with `SIGTERM`; the Go server finishes requests in progress first. Keep `stop_grace_period` at 30 s or more.

## Healthcheck

The image reports its health to Docker: every 30 s it calls `/up` on the web server. Any answer below 500 counts as healthy, so apps without an `/up` route are covered too; no answer or a 5xx three times in a row marks the container unhealthy. The first 60 s after start do not count, which leaves time for migrations. Other containers can wait for it with `depends_on: { app: { condition: service_healthy } }`.

## Configuration

| Variable | Default | Description |
| :--- | :--- | :--- |
| `HTTP_PORT` | `8000` | Port the Go server listens on (sets `SERVER_PORT`). |
| `ENABLE_QUEUE_WORKER` | `false` | Runs `./app queue:work`. Replaces a separate queue container. |
| `ENABLE_SCHEDULE_WORKER` | `false` | Runs `./app schedule:work`. |
| `PROD_RUN_MIGRATE` | `false` | Runs `./app migrate --force` on boot. |
| `PROD_RUN_DBSEED` | `false` | Runs `./app db:seed --force` on boot. |

All other settings are the application's own `.env` values.
