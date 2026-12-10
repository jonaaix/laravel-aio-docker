# Build ideas

- 2026-11-22 [agent]: Run Vite on the Bun runtime too (`bun --bun run dev/build`), today `bun run` honours Vite's node shebang so only install and script start use Bun
- 2026-11-22 [agent]: fpm-claude beta build reuses the system Bun instead of installing a second copy into laravel's home
- 2026-12-10 [user]: Split the dev toolchains into `1.3-go-dev` / `1.3-rust-dev` tags on top of the runtime images; production would drop from ~540 to ~250 MB (go) and ~1.3 GB to ~440 MB (rust), layer sums
