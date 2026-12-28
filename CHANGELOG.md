# Changelog

## Version 1.3.9
- Add the `go` variant (`ghcr.io/jonaaix/laravel-aio:1.3-go`) for Laravel for Go applications. An Alpine image (Bash, Supervisor, curl, the shell tools of the PHP variants, the MySQL, PostgreSQL and SQLite clients, Go 1.27, air, Node.js and npm; no Chromium or OCR) that runs the application's compiled binary from `/app/app`. With `ENV_DEV=true` the same image runs the project mounted at `/app` instead: air rebuilds and restarts the web server, queue worker and scheduler on every change, `go mod download` and `npm install` run once on boot, migrations and seeders are skipped, and `DEV_NPM_RUN_DEV` adds the Vite dev server (`npm run dev:vite -- --host`). The Go module and build cache live in `/go`, ready for a named volume. One entrypoint with the `LARAVEL GO AIO` banner checks `APP_KEY`, optionally runs migrations and seeders (`PROD_RUN_MIGRATE`, `PROD_RUN_DBSEED`), and starts the web server plus the queue worker (`ENABLE_QUEUE_WORKER`) and scheduler (`ENABLE_SCHEDULE_WORKER`) under Supervisor, so a separate queue container is no longer needed. `HTTP_PORT`, the custom before/after boot scripts and the graceful shutdown work as in the PHP variants. The build workflow publishes it via `build_go`; build it locally with `./build-image.sh go`.
- Add the `rust` variant (`ghcr.io/jonaaix/laravel-aio:1.3-rust`) for Laravel for Rust applications. Same runtime as `go` — binary at `/app/app`, `APP_KEY` check, `PROD_RUN_MIGRATE`, `PROD_RUN_DBSEED`, web server, `ENABLE_QUEUE_WORKER` and `ENABLE_SCHEDULE_WORKER` under Supervisor, `LARAVEL RUST AIO` banner — on Debian trixie-slim instead of Alpine, because Rust release builds link against glibc. The scheduler is one long-running process that runs `./app schedule:run` at the start of every minute, so no cron is needed. The build workflow publishes it via `build_rust`; build it locally with `./build-image.sh rust`. Go and Rust now share one entrypoint under `src/compiled-runtime/`. With `ENV_DEV=true` the same image runs the project mounted at `/app`: Supervisor runs the starter's `npm run dev:server` and `npm run dev:queue` (nodemon and `cargo run`), the scheduler runs `cargo run -- schedule:run` every minute, `cargo fetch` and `npm install` run once on boot, migrations and seeders are skipped, and `DEV_NPM_RUN_DEV` adds the Vite dev server. For that the image ships the stable Rust toolchain, gcc and Node.js 24; crates and build output live in `/cargo`, ready for a named volume.
- Add a Docker `HEALTHCHECK` to the `go` and `rust` variants: every 30 s the image calls `/up` on the web server and counts any answer below 500 as healthy (apps without `/up` included), with a 60 s start period for migrations. `depends_on: condition: service_healthy` now works for these containers.
- Add the same `HEALTHCHECK` to every PHP variant (`fpm`, `fpm-claude`, `frankenphp`, `roadrunner`, `openswoole`): `/up` through Nginx on `HTTP_PORT`, with a 5-minute start period for Composer, asset builds and migrations. Maintenance mode (503) turns the container unhealthy; `SKIP_LARAVEL_BOOT=true` always counts as healthy.
- Add `ENABLE_VITE_BUILD_WATCH` to every PHP variant: Supervisor runs `vite build --watch` through the resolved package manager, so a server rebuilds its assets on every change without a dev server and without a project-specific boot script. A leftover `public/hot` is removed first. The watcher's memory grows over weeks, so it is restarted once a day and whenever it exceeds `VITE_BUILD_WATCH_MAX_MB` (default `1024`). It also restarts within 5 s of a change to `vite.config.*`, which Vite does not reload in watch mode.
- Fix the Supervisor log path in every variant: the `[supervisord]` section used program keys (`stdout_logfile`, `stderr_logfile`), which Supervisor ignores, so its own log landed in `/app/supervisord.log` and, with a mounted project, in the project root. It now writes to `storage/logs/supervisor/supervisord.log`, rotated at 10 MB with one backup; `docker logs` shows the same lines as before. The folder is created on every boot, also with `SKIP_LARAVEL_BOOT=true`; if `/app` is not writable, the log goes to `/tmp` and Supervisor starts all the same.
- Fix `/robots.txt` and `/favicon.ico` in every PHP variant when the app serves them through a Laravel route instead of a file in `public/`: Nginx answered with status 404 (with the route's content on `fpm`, with the home page on the Octane variants). A file in `public/` still wins, a route now answers with its own status, and without either the answer stays 404.
- Fix PDFs without text from Chromium in the Alpine variants (`fpm`, `frankenphp`, `roadrunner`, `openswoole`) whenever a page uses a standard font such as Arial, `serif`, `sans-serif` or `monospace`. The new PHP extension installer added `ghostscript-fonts` alongside `imagick`; its Type1 fonts took over the standard font names, and Chromium does not draw them. The package is removed again, so FreeFont answers for these names as before. `fpm-claude` is not affected.
- Keep the npm download cache out of `fpm-claude`. It duplicated Codex, claude-threads and the MCP servers and took about 340 MB of the unpacked image.
- Add `ENABLE_REVERB_SERVER` to the `go` variant: Supervisor runs the framework's WebSocket server (`reverb:start`, port 8080) next to the web server, from the compiled binary or, with `ENV_DEV=true`, through air with live reload.
- Compile the application once before the processes start in the `go` variant's development mode. On a first start with an empty `/go` volume, web server, queue worker, scheduler and WebSocket server each compiled everything at the same time. A build error is logged and does not stop the container.

## Version 1.3.8
- **Remove the `ai-agent` variant.** The PHP-free agent runtime is no longer built; the published `1.3-ai-agent` tag stays in the registry but gets no further updates. Use `fpm-claude` for AI-assisted work.
- Ship Bun in all variants (`fpm`, `fpm-claude`, `frankenphp`, `openswoole`, `roadrunner`), installed under `/opt/bun` and linked to `/usr/local/bin/bun`. Boot installs and builds frontend assets with Bun when the project has a `bun.lock` / `bun.lockb`, with npm otherwise; `JS_PACKAGE_MANAGER=npm|bun` overrides the detection. `DEV_NPM_RUN_DEV` follows the same choice and starts Vite through Bun or npm.
- Ship the OpenAI Codex CLI (`@openai/codex`) in the `fpm-claude` and `ai-agent` variants, installed globally alongside `claude`, `opencode` and the MCP servers.
- Install the `ftp` PHP extension (`ext-ftp`) in all PHP image variants (`fpm`, `fpm-claude`, `frankenphp`, `openswoole`, `roadrunner`), so Laravel's FTP filesystem driver works out of the box.
- Install `poppler-utils` (`pdftotext`, `pdftoppm`, `pdfimages`, …) and `tesseract-ocr` with language data for German, English, French, Italian, Spanish and Polish (plus `osd` for automatic page-orientation/script detection) in all image variants, so PDFs can be read and scanned documents/images OCR'd out of the box (`tesseract scan.png - -l deu+eng`). Not all languages are shipped to keep the images small (the full set adds ~700 MB); further languages can be added per project (`apk add tesseract-ocr-data-<lang>` on Alpine, `apt-get install tesseract-ocr-<lang>` on Debian).
- Run the Playwright MCP as a long-lived HTTP daemon (`127.0.0.1:9223`, `--headless --isolated`) instead of a stdio child spawned per Claude session. Register it globally with `claude mcp add --transport http playwright http://localhost:9223/mcp` (the URL must use the name `localhost` — the MCP's DNS-rebinding guard 403s the bare loopback IP). Reason: on stdio every Claude subagent in a session shares one browser context, so parallel `browser_navigate` / `browser_click` / `browser_take_screenshot` calls raced (wrong tab, lost clicks, overwritten screenshots). Over HTTP the MCP hands each connected client its own context by default, isolating parallel subagents. Applies to both `fpm-claude` and `ai-agent`; managed by Supervisor (`playwright-mcp.conf`, `priority=100`) so it comes up before `claude-threads` and any consumer, with the entrypoint waiting for the port before signalling READY. `context7` stays on stdio — a doc-lookup server holds no shared state.
- Extend the shipped `CLAUDE.md` (both variants) with a screenshot-namespacing rule: parallel subagents nest files under `.playwright-mcp/<agent-slug>/<name>.png` (a session-stable 6–8 hex slug) so same-basename shots from concurrent agents no longer clobber each other.
- **Remove `php-lsp` from `fpm-claude`.** The language server leaked memory badly enough to destabilise long-running containers, so the image no longer ships or enforces it: the binary, the `claude-code-lsps` marketplace clone, the `.lsp.json` build-time patching, the `enabledPlugins` seed and the `CLAUDE.md` "prefer the LSP tool" rule are all gone. A project that wants it can still install the plugin itself (`claude plugin marketplace add Piebald-AI/claude-code-lsps` + `claude plugin install php-lsp@claude-code-lsps`) — it is simply not imposed by the image. The plugin-seeding machinery (`merge-plugins.js` and `/opt/claude-defaults/plugins/`) is dropped with it; `php-lsp` was the only plugin it ever seeded.
- Drop the boot-time storage permission fixer. It dated from the root era, when PHP-FPM workers ran as `www-data`; since all variants run as `laravel` it changed nothing, yet its per-file `chown`/`chmod` over `storage` and `bootstrap/cache` could stall boot for minutes on large storage folders. Only the Passport key step (`chmod 600 storage/oauth-*.key`) remains. For files owned by another user, run `fix-laravel-project-permissions.sh` manually.

## Version 1.3.7
- Add the `ai-agent` variant — a PHP-free AI-agent runtime (`ghcr.io/jonaaix/laravel-aio:1.3-ai-agent`) built on `node:22`. Ships the Claude Code CLI, opencode and claude-threads, the Playwright MCP + Chromium for browsing/screenshots, a Python 3 virtualenv (csvkit, pandas, openpyxl, matplotlib, …) so agents can write and run their own scripts, plus a data/reporting toolkit (`ripgrep`, `jq`, `pandoc`, `sqlite3`, `miller`, `imagemagick`). Drops everything PHP-specific (PHP, Composer, nginx, php-fpm, php-lsp, Xdebug). Built for non-coding agents; the coding agent stays in `fpm-claude`.
- Add persona support: mount an `AI_PERSONA.md` (default path `/app/AI_PERSONA.md`, override via `AI_PERSONA_FILE`) and its contents are appended last to the agent's `CLAUDE.md` on boot, so an operator can program a single image into a purpose-built agent. Works in both the `ai-agent` and `fpm-claude` variants.
- Unify the AI feature switches across both variants under new opt-in env vars — `ENABLE_CLAUDE_THREADS`, `ENABLE_AI_NONTECH_MODE`, `ENABLE_AI_SOFTDEV_MODE` — and decouple them from `ENV_DEV`. The legacy `DEV_ENABLE_CLAUDE_THREADS` / `DEV_ENABLE_CLAUDE_NONTECH_MODE` / `DEV_ENABLE_CLAUDE_SOFTDEV_MODE` names keep working as hidden aliases.
- Refactor the Claude prompt fragments into `src/shared/claude-defaults/` so both variants compose from the same source. The combined `CLAUDE.threads.md` was split into a shared chat-bridge fragment and an `fpm-claude`-only `CLAUDE.threads.coding.md` (git workflow / patch handling), which don't apply to non-coding agents.

## Version 1.3.6 (PHP 8.4 and PHP 8.5)
- Fix Claude config and MCP servers never updating on existing deployments (fpm-claude). The `claude-defaults` and globally-installed MCP servers (`claude-threads`, `playwright-mcp`, …) lived under `/home/laravel`, which is a persisted named volume — Docker seeds it from the image only once, so image updates were shadowed forever. Both now live under `/opt`, outside the volume, and reflect the current image on every container recreate. No compose change needed; rebuild the image and recreate the container.

## Version 1.3.5 (PHP 8.4 and PHP 8.5)
- Install the `sqlite3` CLI in all images so SQLite database dumps/backups work (PHP's PDO driver does not provide the `sqlite3` binary).

## Version 1.3.4 (PHP 8.4 and PHP 8.5)
- Add `HTTP_PORT` env var to configure the Nginx listen port at runtime (default `8000`). Works across all variants and lets you keep host/container ports symmetric.

## Version 1.3.3 (PHP 8.4 and PHP 8.5)
- Fix permission fixer overwriting Laravel Passport OAuth keys (`storage/oauth-*.key`) with `664`. Passport requires `600` and will refuse to load the private key otherwise.

## Version 1.3.2 (PHP 8.4 and PHP 8.5)
- Moved image registry to GitHub (ghcr.io)
- Automatically generate `APP_KEY` on first run if not set to prevent boot errors

## Version 1.3.1 (PHP 8.4)
- Replace Laravel Scheduler cron with Supervisor task
- Install supercronic instead of cron, config via /etc/supercronic.txt
- Supervisor log output to stdout/stderr


## Version 1.3 (PHP 8.3, PHP 8.4)
- Add `jq` package to the Docker image for JSON processing.
- Check for `laravel/octane` package in `composer.json` instead of running `php artisan`.
- Add `chromium` and dependencies for painless puppeteer PDF generation.
- Make OCTANE_SERVER in `.env` optional, read from `config/octane.php` if not set.
- Run container as `laravel` user with UID 1000 and GID 1000 by default.
- BREAKING: Default port changed from `80` to `8000` due to reduction of privileges.
- Added a permission fixer script to reset file and dir permissions correctly.

## Version 1.2 (PHP 8.3, PHP 8.4)

- Removed `ENABLE_SUPERVISOR` flag. It will be enabled by default.
- Booting `roadrunner/frankenphp/swoole` will require having a matching `OCTANE_SERVER` set in `.env`
- Laravel Octane will be automatically handled by supervisor
- Storage and cache permissions are now set to `root:www-data`. This will fix bidirectional issues when using a directory mount.
  However, it requires your host user (only on Linux) to be in www-data group `sudo usermod -aG www-data $USERNAME`.
- Removed `fii/vips` driver in favor of `zend.max_allowed_stack_size` to enhance security. ImageMagick would have just slightly worse performance.
- Added `ll` alias for `ls -lsah`

```shell
# Dynamically insert the current user into the Docker configuration
echo "{\"userns-remap\": \"${USER}\"}" > /etc/docker/daemon.json

# Restart Docker service to apply changes
systemctl restart docker
```

