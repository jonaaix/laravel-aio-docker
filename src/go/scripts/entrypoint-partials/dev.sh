DEV_APP_COMMAND="go run ."

verify_dev_source() {
   if [ ! -f /app/go.mod ]; then
      log_error "ENV_DEV=true needs the project mounted at /app, but /app/go.mod is missing"
      exit 1
   fi
   log_ok "Project source found, running with live reload"
}

prepare_dev_source() {
   download_go_modules
   warm_go_build_cache
   install_js_dependencies
}

download_go_modules() {
   log_info "Downloading Go modules..."
   if go mod download; then
      log_ok "Go modules ready"
   else
      log_error "Downloading Go modules failed"
      exit 1
   fi
}

# A build error only warns: air reports it again and retries on every change, so it can still be fixed from inside.
warm_go_build_cache() {
   log_info "Compiling the application..."
   if go build -o /dev/null .; then
      log_ok "Application compiled"
   else
      log_warn "The application does not compile yet"
   fi
}
