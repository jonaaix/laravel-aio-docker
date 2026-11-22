# Bun support

## Goal
All Laravel images ship Bun. Boot installs and builds frontend assets with Bun or npm, chosen per project; `DEV_NPM_RUN_DEV` starts Vite through the same package manager. Done when an Alpine and a Debian image boot a project with `bun.lock` through `bun install` / `bun run build`.

## Milestones
- [x] Bun in fpm, frankenphp, openswoole, roadrunner, fpm-claude (`/opt/bun`, linked to `/usr/local/bin/bun`)
- [x] Package manager resolution in `laravel.sh` (install + build)
- [x] `DEV_NPM_RUN_DEV` follows the resolved manager (`vite-dev-server.bun.conf`)
- [x] Docs + changelog
- [x] Local Alpine build verified (fpm, PHP 8.4)

## State
Done. Verified on a local fpm image with a fresh Laravel app: prod boot runs `bun install` + `bun run build`; dev boot starts Vite via `bun run dev --host`; `JS_PACKAGE_MANAGER=npm` switches both back to npm. Debian (`fpm-claude`) not built locally; same installer as gamma.

## Decisions
- Resolution order: `JS_PACKAGE_MANAGER=npm|bun`, else `bun.lock`/`bun.lockb` → bun, else npm. User chose lockfile detection plus override.
- Bun installed system-wide like gamma, outside the persisted home, so image updates reach existing containers.
- Alpine has no `bun` apk package (3.24); the official installer picks the musl build and needs `libstdc++` + `libgcc`.
- No `DEV_BUN_RUN_DEV`: the dev server follows the same resolution as install, so the two can never disagree. `DEV_NPM_RUN_DEV` keeps its name for compose compatibility.
- `DEV_FORCE_NPM_INSTALL` keeps its name and applies to whichever manager is resolved.

## Open
