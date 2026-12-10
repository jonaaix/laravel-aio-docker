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
