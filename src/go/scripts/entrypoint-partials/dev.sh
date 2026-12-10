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

install_js_dependencies() {
   if [ ! -f /app/package.json ]; then
      log_skip "No package.json, skipping npm install"
      return 0
   fi
   if [ -n "$(ls -A /app/node_modules 2>/dev/null)" ] && [ "$DEV_FORCE_NPM_INSTALL" != "true" ]; then
      log_skip "node_modules already exists, skipping npm install"
      return 0
   fi
   log_info "Installing JS dependencies with npm..."
   if npm install --no-audit; then
      log_ok "JS dependencies installed"
   else
      log_error "npm install failed"
      exit 1
   fi
}
