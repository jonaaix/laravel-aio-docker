dev_mode() {
   [ "$ENV_DEV" = "true" ] && declare -F prepare_dev_source > /dev/null
}

verify_app() {
   if dev_mode; then
      verify_dev_source
      return 0
   fi
   if [ "$ENV_DEV" = "true" ]; then
      log_warn "ENV_DEV=true has no effect in the ${IMAGE_VARIANT} image, running /app/app"
   fi
   if [ ! -x /app/app ]; then
      log_error "No application binary at /app/app"
      exit 1
   fi
   log_ok "Application binary found"
}

ensure_app_key() {
   if [ -n "$APP_KEY" ]; then
      log_skip "APP_KEY is set"
      return 0
   fi
   if dev_mode && grep -qE '^APP_KEY=.+' /app/.env 2>/dev/null; then
      log_skip "APP_KEY is set in .env"
      return 0
   fi
   if dev_mode; then
      log_error "APP_KEY is empty. Create one with: go run . key:generate --show, then set it in .env"
   else
      log_error "APP_KEY is empty. Create one with: ./app key:generate --show, then set it in .env"
   fi
   exit 1
}

create_storage_paths() {
   mkdir -p /app/storage/logs/supervisor /app/storage/framework/sessions /app/storage/app/private /app/storage/app/public
   log_ok "Storage paths ready"
}

configure_server() {
   export SERVER_HOST="${SERVER_HOST:-0.0.0.0}"
   export SERVER_PORT="${HTTP_PORT:-8000}"
   log_ok "Web server will listen on ${SERVER_HOST}:${SERVER_PORT}"
}

run_migrations() {
   if dev_mode; then
      log_skip "ENV_DEV=true, no automatic migrations"
      return 0
   fi
   if [ "$PROD_RUN_MIGRATE" != "true" ]; then
      log_skip "Automatic migrations disabled (PROD_RUN_MIGRATE != true)"
      return 0
   fi
   log_info "Running migrations..."
   if /app/app migrate --force; then
      log_ok "Migrations done"
   else
      log_error "Migrations failed"
      exit 1
   fi
}

run_seeds() {
   if dev_mode; then
      log_skip "ENV_DEV=true, no automatic seeding"
      return 0
   fi
   if [ "$PROD_RUN_DBSEED" != "true" ]; then
      log_skip "Automatic seeding disabled (PROD_RUN_DBSEED != true)"
      return 0
   fi
   log_info "Seeding the database..."
   if /app/app db:seed --force; then
      log_ok "Seeding done"
   else
      log_error "Seeding failed"
      exit 1
   fi
}
