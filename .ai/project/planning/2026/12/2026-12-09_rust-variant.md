# rust: runtime image for Laravel for Rust

## Goal

A `rust` variant (`1.3-rust`) runs a compiled Laravel for Rust binary from `/app/app` the way `go` runs a Go binary:
web server, optional queue worker and scheduler under Supervisor, migrations and seeders on boot. Finished when the
official starter app, built with the Dockerfile from `docs/variants/rust.md`, boots in the image and serves `/up`.

## Milestones

- [x] Shared runtime for compiled apps in `src/compiled-runtime/`, Go switched over without behaviour change
- [x] `src/rust/` image, scheduler loop, build script, CI matrix job, docs page, README, CHANGELOG
- [x] Entrypoint smoke test in `debian:trixie-slim` with a fake binary: migrate, seed, three processes, `schedule:run`
      on the minute, graceful shutdown
- [ ] Image built and checked with the official starter app (user builds)

## State

- Not built. Go's image has not been rebuilt since its scripts moved to `src/compiled-runtime/`.

## Decisions

- Debian trixie-slim, not Alpine: Rust release builds link against glibc; the docs example builds on
  `rust:1-slim-trixie` so the libraries match.
- Scheduler as one long-running process, like the PHP images (user): `scheduler.sh` runs `./app schedule:run` in the
  background at the start of every minute. Laravel for Rust documents `schedule:work` only for its dev CLI, so the
  image does not rely on the binary having it.
- `db:seed` exists in the binary (crate source `src/db/seed.rs`), so `PROD_RUN_DBSEED` works as in `go`.
- Publicly documented like `go`.

## Open

- Nothing.
