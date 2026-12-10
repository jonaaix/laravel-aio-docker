# go: development mode in the same image

## Goal

`1.3-go` runs locally and in production like the PHP variants: with the project mounted at `/app` and
`ENV_DEV=true` it runs the source with live reload instead of `/app/app`; `DEV_NPM_RUN_DEV=true` adds Vite. Without
`ENV_DEV` the image behaves as before. Finished when machine-atlas runs on the image without its own dev stage.

## Milestones

- [x] Go 1.27, air v1.67.4 and Node/npm in `src/go/Dockerfile`; `/go` and `/app/node_modules` owned by `laravel`
- [x] Dev mode in `src/compiled-runtime/` gated on the variant's `dev.sh`; Go's `dev.sh` and `*.dev.conf` files
- [x] Smoke test with the existing image, mounted scripts and stub binaries: dev, prod, no `dev.sh`, missing `go.mod`
- [x] Docs (`docs/variants/go.md`), README, CHANGELOG
- [x] Image built and checked with a real Go project: web, queue, Vite, reload on `.go` and `.env` changes
- [x] machine-atlas switched over (its commit 055b2d7)

## State

- Done and merged into `dev`; `1.3-go` built locally (700 MB); machine-atlas runs on it.

## Decisions

- One image for local and production (user, 2026-12-10), knowing it grows from 205 MB to 700 MB: Go toolchain
  291 MB, Node/npm ~70 MB, air 17 MB. A separate `1.3-go-dev` tag was put off, see `ideapool/build.md`.

- Dev mode exists only where the variant ships `entrypoint-partials/dev.sh` (Go). Rust keeps its behaviour; with
  `ENV_DEV=true` it only logs a warning.
- air is installed into the image at build time instead of `go run …air@…` at runtime, so two processes never
  download it in parallel.
- Supervisor runs air directly for web, queue and scheduler, each worker with its own `tmp_dir`; Vite runs
  `npm run dev:vite -- --host`, because the starter's `dev` script also starts server and queue.
- As in PHP, migrations and seeders never run on boot in dev mode.
- npm only, no Bun in this image. Node comes from Alpine (currently 26), which meets the starter's `engines`.

## Open

- Nothing.
