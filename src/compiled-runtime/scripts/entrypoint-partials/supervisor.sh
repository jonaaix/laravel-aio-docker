SUPERVISOR_COMPILED=/etc/supervisor/conf.d/laravel-worker-compiled.conf
SUPERVISOR_PIDFILE=/app/storage/logs/supervisor/supervisord.pid

init_supervisor_config() {
   cat /etc/supervisor/conf.d/supervisor-header.conf > "$SUPERVISOR_COMPILED"
}

_supervisor_append() {
   echo "" >> "$SUPERVISOR_COMPILED"
   cat "/etc/supervisor/conf.d/$1" >> "$SUPERVISOR_COMPILED"
}

_supervisor_append_program() {
   if dev_mode; then
      _supervisor_append "$1.dev.conf"
   else
      _supervisor_append "$1.conf"
   fi
}

supervisor_add_web_server() {
   log_step "Adding web server on port ${SERVER_PORT}..."
   _supervisor_append_program "web-server"
}

supervisor_add_queue_if_enabled() {
   if [ "$ENABLE_QUEUE_WORKER" != "true" ]; then
      log_skip "Queue worker disabled (ENABLE_QUEUE_WORKER != true)"
      return 0
   fi
   log_step "Adding queue worker..."
   _supervisor_append_program "queue-worker"
}

supervisor_add_schedule_if_enabled() {
   if [ "$ENABLE_SCHEDULE_WORKER" != "true" ]; then
      log_skip "Scheduler disabled (ENABLE_SCHEDULE_WORKER != true)"
      return 0
   fi
   log_step "Adding scheduler..."
   _supervisor_append_program "schedule-worker"
}

supervisor_add_reverb_if_enabled() {
   if [ ! -f /etc/supervisor/conf.d/reverb-server.conf ]; then
      [ "$ENABLE_REVERB_SERVER" = "true" ] && log_warn "ENABLE_REVERB_SERVER=true has no effect in the ${IMAGE_VARIANT} image"
      return 0
   fi
   if [ "$ENABLE_REVERB_SERVER" != "true" ]; then
      log_skip "Reverb server disabled (ENABLE_REVERB_SERVER != true)"
      return 0
   fi
   log_step "Adding Reverb server..."
   _supervisor_append_program "reverb-server"
}

supervisor_add_vite_dev_if_enabled() {
   if ! dev_mode || [ "$DEV_NPM_RUN_DEV" != "true" ]; then
      return 0
   fi
   log_step "Adding Vite dev server..."
   _supervisor_append "vite-dev-server.conf"
}

start_supervisor() {
   supervisord -n -c "$SUPERVISOR_COMPILED" &
   log_ok "Supervisor started"
}
