# Build ideas

- 2026-11-22 [agent]: Run Vite on the Bun runtime too (`bun --bun run dev/build`), today `bun run` honours Vite's node shebang so only install and script start use Bun
- 2026-11-22 [agent]: fpm-claude beta build reuses the system Bun instead of installing a second copy into laravel's home
- 2026-12-10 [user]: Split Go dev tools into a `1.3-go-dev` tag on top of `1.3-go`, so production stays at 205 MB instead of 700 MB
