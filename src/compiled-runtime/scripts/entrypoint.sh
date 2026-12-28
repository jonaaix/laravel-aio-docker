#!/bin/bash

PARTIALS_DIR="$(dirname "${BASH_SOURCE[0]}")/entrypoint-partials"
. "$PARTIALS_DIR/log.sh"
. "$PARTIALS_DIR/supervisor.sh"
. "$PARTIALS_DIR/lifecycle.sh"
. "$PARTIALS_DIR/app.sh"
. "$PARTIALS_DIR/js.sh"
. "$PARTIALS_DIR/agents.sh"
[ -f "$PARTIALS_DIR/dev.sh" ] && . "$PARTIALS_DIR/dev.sh"
[ -f "$PARTIALS_DIR/claude.sh" ] && . "$PARTIALS_DIR/claude.sh"

print_banner
register_shutdown_handler
prepare_agents

log_phase "🪝  Pre-boot hooks"
run_before_boot_hooks

log_phase "🔍  Application check"
verify_app
ensure_app_key
create_storage_paths
configure_server
dev_mode && prepare_dev_source

log_phase "🗄️   Database"
run_migrations
run_seeds

log_phase "🎛️   Supervisor"
init_supervisor_config
supervisor_add_web_server
supervisor_add_queue_if_enabled
supervisor_add_schedule_if_enabled
supervisor_add_reverb_if_enabled
supervisor_add_agents
supervisor_add_vite_dev_if_enabled
start_supervisor
wait_for_agents

log_phase "🚀  Ready"
log_ok "LARAVEL ${IMAGE_VARIANT^^} READY"

run_after_boot_hooks

wait_forever
