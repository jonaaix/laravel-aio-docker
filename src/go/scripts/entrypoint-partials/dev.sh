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
