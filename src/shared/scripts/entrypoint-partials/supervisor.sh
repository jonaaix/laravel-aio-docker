# Supervisor config assembly. Each function appends a worker config to the compiled file.
# Call init_supervisor_config first; start_supervisor last.

SUPERVISOR_COMPILED=/etc/supervisor/conf.d/laravel-worker-compiled.conf

init_supervisor_config() {
   local default_log_dir="/app/storage/logs/supervisor"
   local log_dir="$default_log_dir"
   if ! { mkdir -p "$log_dir" && touch "$log_dir/supervisord.log"; } 2>/dev/null; then
      log_dir=/tmp
      log_warn "$default_log_dir is not writable — Supervisor logs to $log_dir"
   fi
   sed "s#${default_log_dir}#${log_dir}#" /etc/supervisor/conf.d/supervisor-header.conf > "$SUPERVISOR_COMPILED"
}

# Internal: append a worker config file to the compiled config.
_supervisor_append() {
   local conf="/etc/supervisor/conf.d/$1"
   echo "" >> "$SUPERVISOR_COMPILED"
   cat "$conf" >> "$SUPERVISOR_COMPILED"
}

supervisor_add_supercronic() {
   log_step "Adding supercronic worker..."
   _supervisor_append "supercronic-worker.conf"
}

supervisor_add_schedule() {
   [ "$SKIP_LARAVEL_BOOT" != "true" ] || return 0
   log_step "Adding schedule worker..."
   _supervisor_append "schedule-worker.conf"
}

supervisor_add_queue_if_enabled() {
   [ "$SKIP_LARAVEL_BOOT" != "true" ] || return 0
   if [ "$ENABLE_QUEUE_WORKER" != "true" ]; then
      return 0
   fi
   log_step "Adding queue worker..."
   _supervisor_append "queue-worker.conf"
}

supervisor_add_horizon_if_enabled() {
   [ "$SKIP_LARAVEL_BOOT" != "true" ] || return 0
   if [ "$ENABLE_HORIZON_WORKER" != "true" ]; then
      return 0
   fi
   log_step "Adding Horizon worker..."
   _supervisor_append "horizon-worker.conf"
}

supervisor_add_reverb_if_enabled() {
   [ "$SKIP_LARAVEL_BOOT" != "true" ] || return 0
   if [ "$ENABLE_REVERB_SERVER" != "true" ]; then
      return 0
   fi
   log_step "Adding Reverb server..."
   _supervisor_append "reverb-server.conf"
}

# Playwright MCP HTTP daemon — registered globally in the image as
# `claude mcp add --transport http playwright http://localhost:9223/mcp`. Runs in both
# fpm-claude variants regardless of ENABLE_CLAUDE_THREADS: an interactive shell can
# open a Claude session at any time and expects the MCP to already be up.
supervisor_add_playwright_mcp() {
   [ "$IMAGE_VARIANT" = "fpm-claude" ] || return 0
   log_step "Adding Playwright MCP server..."
   _supervisor_append "playwright-mcp.conf"
}

# claude-threads worker — opt-in in the fpm-claude variants
# via ENABLE_CLAUDE_THREADS (legacy alias: DEV_ENABLE_CLAUDE_THREADS). Not tied to ENV_DEV.
# _ai_threads_enabled is defined in claude.sh (sourced before this runs).
supervisor_add_claude_threads_if_enabled() {
   [ "$IMAGE_VARIANT" = "fpm-claude" ] || return 0
   _ai_threads_enabled || return 0
   log_step "Adding claude-threads worker..."
   _supervisor_append "claude-threads.conf"
}

# Agent chat — only in fpm-orbit (IMAGE_ORBIT=1), opt-in via ENABLE_AGENT_CHAT.
supervisor_add_agent_chat_if_enabled() {
   [ "$IMAGE_ORBIT" = "1" ] || return 0
   [ "$ENABLE_AGENT_CHAT" = "true" ] || return 0
   log_step "Adding agent chat..."
   _supervisor_append "agent-chat.conf"
}

supervisor_add_vite_dev_if_enabled() {
   if [ "$DEV_NPM_RUN_DEV" != "true" ] || [ "$ENV_DEV" != "true" ]; then
      return 0
   fi
   resolve_js_package_manager
   log_step "Adding Vite dev server ($JS_PM)..."
   if [ "$JS_PM" = "bun" ]; then
      _supervisor_append "vite-dev-server.bun.conf"
   else
      _supervisor_append "vite-dev-server.conf"
   fi
}

supervisor_add_vite_build_watch_if_enabled() {
   [ "$SKIP_LARAVEL_BOOT" != "true" ] || return 0
   [ "$ENABLE_VITE_BUILD_WATCH" = "true" ] || return 0
   log_step "Adding Vite build watcher..."
   _supervisor_append "vite-build-watch.conf"
}

# Validates OCTANE_SERVER env / config consistency, then appends octane worker config.
# Self-gates on PHP_RUNTIME_CONFIG != "fpm" and SKIP_LARAVEL_BOOT.
supervisor_add_octane_if_enabled() {
   [ "$SKIP_LARAVEL_BOOT" != "true" ] || return 0
   [ "$PHP_RUNTIME_CONFIG" != "fpm" ] || return 0

   local octane_server
   octane_server=${LARAVEL_ENV[OCTANE_SERVER]}

   if [ -z "$octane_server" ]; then
      # Try to read from config/octane.php
      octane_server=$(grep -E 'env\(\s*["'"'"']OCTANE_SERVER["'"'"']\s*,\s*["'"'"'][^"'"'"']+["'"'"']' config/octane.php | sed -E 's/.*OCTANE_SERVER["'"'"']\s*,\s*["'"'"']([^"'"'"']+)["'"'"'].*/\1/')
   fi

   if [ -z "$octane_server" ]; then
      log_error "Could not find OCTANE_SERVER in .env or config/octane.php."
      exit 1
   fi

   if [ "$PHP_RUNTIME_CONFIG" != "$octane_server" ]; then
      log_error "Mismatch between PHP_RUNTIME_CONFIG ($PHP_RUNTIME_CONFIG) and OCTANE_SERVER ($octane_server)."
      log_error "Please ensure they are consistent."
      exit 1
   fi

   log_step "Adding Octane worker..."
   if [ "$ENV_DEV" = "true" ]; then
      _supervisor_append "octane-worker-dev.conf"
   else
      # Best practice for Octane: 2x CPU cores (Laravel runs blocking PHP, so I/O waits stall workers).
      export OCTANE_WORKERS=$(( $(nproc) * 2 ))
      log_step "Octane workers: $OCTANE_WORKERS ($(nproc) cores * 2)"
      _supervisor_append "octane-worker-prod.conf"
   fi
}

start_supervisor() {
   supervisord -n -c "$SUPERVISOR_COMPILED" &
   log_ok "Supervisor started"
}
