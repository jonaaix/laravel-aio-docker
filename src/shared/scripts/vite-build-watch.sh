#!/bin/bash

. /scripts/entrypoint-partials/log.sh
. /scripts/entrypoint-partials/laravel.sh

# Vite's watcher grows without bound over weeks, so it is restarted daily and above a memory limit.
MAX_AGE_SECONDS=86400
MAX_MB="${VITE_BUILD_WATCH_MAX_MB:-1024}"

cd /app || exit 1
rm -f public/hot
resolve_js_package_manager

if [ "$JS_PM" = "bun" ]; then
   setsid bun run build --watch &
else
   setsid npm run build -- --watch &
fi
watcher=$!

stop_watcher() {
   kill -TERM -- "-$watcher" 2>/dev/null
   wait "$watcher" 2>/dev/null
}

trap 'stop_watcher; exit 0' TERM INT

watcher_mb() {
   local total_kb=0 pid kb
   for pid in $(pgrep -s "$watcher"); do
      kb=$(awk '/^VmRSS:/ { print $2 }' "/proc/$pid/status" 2>/dev/null)
      total_kb=$((total_kb + ${kb:-0}))
   done
   echo $((total_kb / 1024))
}

config_stamp() {
   local files=(vite.config.*)
   [ -e "${files[0]}" ] || return 0
   stat -c '%n %Y' "${files[@]}" 2>/dev/null
}

started=$(date +%s)
config=$(config_stamp)
while kill -0 "$watcher" 2>/dev/null; do
   sleep 5 &
   wait $!
   if [ "$(config_stamp)" != "$config" ]; then
      log_info "Vite config changed, restarting the build watcher"
      break
   fi
   if [ $(($(date +%s) - started)) -ge "$MAX_AGE_SECONDS" ]; then
      log_info "Vite build watcher ran for a day, restarting"
      break
   fi
   used_mb=$(watcher_mb)
   if [ "$used_mb" -ge "$MAX_MB" ]; then
      log_warn "Vite build watcher uses ${used_mb} MB (limit ${MAX_MB} MB), restarting"
      break
   fi
done

stop_watcher
exit 1
