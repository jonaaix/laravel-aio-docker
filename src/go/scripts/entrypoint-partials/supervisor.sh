SUPERVISOR_COMPILED=/etc/supervisor/conf.d/laravel-worker-compiled.conf
SUPERVISOR_PIDFILE=/app/storage/logs/supervisor/supervisord.pid

init_supervisor_config() {
   cat /etc/supervisor/conf.d/supervisor-header.conf > "$SUPERVISOR_COMPILED"
}

_supervisor_append() {
   echo "" >> "$SUPERVISOR_COMPILED"
   cat "/etc/supervisor/conf.d/$1" >> "$SUPERVISOR_COMPILED"
}

supervisor_add_web_server() {
   log_step "Adding web server on port ${SERVER_PORT}..."
   _supervisor_append "web-server.conf"
}

supervisor_add_queue_if_enabled() {
   if [ "$ENABLE_QUEUE_WORKER" != "true" ]; then
      log_skip "Queue worker disabled (ENABLE_QUEUE_WORKER != true)"
      return 0
   fi
   log_step "Adding queue worker..."
   _supervisor_append "queue-worker.conf"
}

supervisor_add_schedule_if_enabled() {
   if [ "$ENABLE_SCHEDULE_WORKER" != "true" ]; then
      log_skip "Scheduler disabled (ENABLE_SCHEDULE_WORKER != true)"
      return 0
   fi
   log_step "Adding scheduler..."
   _supervisor_append "schedule-worker.conf"
}

start_supervisor() {
   supervisord -n -c "$SUPERVISOR_COMPILED" &
   log_ok "Supervisor started"
}
