print_banner() {
   cat <<'BANNER'

██╗      █████╗ ██████╗  █████╗ ██╗   ██╗███████╗██╗          ██████╗  ██████╗      █████╗   ██╗   ██████╗
██║     ██╔══██╗██╔══██╗██╔══██╗██║   ██║██╔════╝██║         ██╔════╝ ██╔═══██╗    ██╔══██╗  ██║  ██╔═══██╗
██║     ███████║██████╔╝███████║██║   ██║█████╗  ██║         ██║  ███╗██║   ██║    ███████║  ██║  ██║   ██║
██║     ██╔══██║██╔══██╗██╔══██║╚██╗ ██╔╝██╔══╝  ██║         ██║   ██║██║   ██║    ██╔══██║  ██║  ██║   ██║
███████╗██║  ██║██║  ██║██║  ██║ ╚████╔╝ ███████╗███████╗    ╚██████╔╝╚██████╔╝    ██║  ██║  ██║  ╚██████╔╝
╚══════╝╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝  ╚═══╝  ╚══════╝╚══════╝     ╚═════╝  ╚═════╝     ╚═╝  ╚═╝  ╚═╝   ╚═════╝

BANNER

   log_info "User: $(whoami), UID: $(id -u)"
   log_info "Image variant: ${IMAGE_VARIANT:-go}, environment: ${APP_ENV:-production}"
}

shutdown_handler() {
   log_phase "🛑  Graceful shutdown"

   if pgrep supervisord > /dev/null; then
      log_wait "Supervisor — stopping web server and workers..."
      kill -TERM "$(cat "$SUPERVISOR_PIDFILE" 2>/dev/null || pgrep supervisord)" 2>/dev/null || true
      while pgrep supervisord > /dev/null; do
         sleep 0.5
      done
      log_ok "Supervisor stopped"
   fi

   log_ok "Shutdown complete"
   printf '\n👋 👋 👋 👋 👋 👋 👋 👋 👋 👋\n👋 👋 👋 👋 👋 👋 👋 👋 👋 👋\n\n'
   exit 0
}

register_shutdown_handler() {
   trap 'shutdown_handler' SIGINT SIGQUIT SIGTERM
}

run_before_boot_hooks() {
   _run_hooks /custom-scripts/before-boot "before-boot"
}

run_after_boot_hooks() {
   _run_hooks /custom-scripts/after-boot "after-boot"
}

_run_hooks() {
   local dir="$1" label="$2"
   if [ ! -d "$dir" ]; then
      log_skip "No $label scripts"
      return 0
   fi
   log_info "Running $label custom scripts..."
   for f in "$dir"/*.sh; do
      [ -e "$f" ] || continue
      log_step "$f"
      bash "$f" || true
   done
}

wait_forever() {
   while true; do
      tail -f /dev/null &
      wait ${!}
   done
}
