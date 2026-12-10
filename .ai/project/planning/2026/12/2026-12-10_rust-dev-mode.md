# rust: development mode in the same image

## Goal

`1.3-rust` gets the dev mode `1.3-go` has (`2026-12-10_go-dev-mode.md`): with the project mounted at `/app` and
`ENV_DEV=true` it runs the source with live reload instead of `/app/app`. Finished when the official starter
(`laravel new --rust`) runs in the image with web, queue, scheduler and Vite, and rebuilds on a source change.

## Milestones

- [x] Rust toolchain, gcc and Node 24 in `src/rust/Dockerfile`; `/cargo` and `/app/node_modules` owned by `laravel`
- [x] `src/rust/scripts/entrypoint-partials/dev.sh` and `*.dev.conf`; `npm install` and the Vite config shared in
      `src/compiled-runtime/`
- [x] Docs (`docs/variants/rust.md`), README, CHANGELOG
- [x] Image built (1.73 GB) and checked with the official starter: web, queue, scheduler, Vite, rebuild on a
      source change, builds in `/cargo/target`; Go dev and Rust production re-checked

## State

- Done and merged into `dev`; `1.3-rust` built locally. Not pushed.

## Decisions

- Web and queue run the starter's own `npm run dev:server` / `dev:queue` (nodemon from the project's
  `node_modules`, `cargo run`), not a watcher baked into the image: unlike Go's scripts they download nothing at
  runtime, and the project keeps control of what is watched.
- Scheduler in dev: `scheduler.sh` runs `cargo run --quiet -- schedule:run` every minute, the same loop as in
  production.
- `CARGO_TARGET_DIR=/cargo/target`, so Linux builds never land in the host's `target/` and the volume keeps them.
- Node from `node:24-trixie-slim`: Debian trixie ships Node 20, below the starter's `engines`.
- Toolchain in the production image as for Go (user, 2026-12-10).

## Open

- Nothing.
