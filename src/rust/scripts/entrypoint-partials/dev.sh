DEV_APP_COMMAND="cargo run --quiet --"

verify_dev_source() {
   if [ ! -f /app/Cargo.toml ]; then
      log_error "ENV_DEV=true needs the project mounted at /app, but /app/Cargo.toml is missing"
      exit 1
   fi
   log_ok "Project source found, running with live reload"
}

prepare_dev_source() {
   fetch_crates
   install_js_dependencies
}

fetch_crates() {
   log_info "Fetching crates..."
   if cargo fetch; then
      log_ok "Crates ready"
   else
      log_error "Fetching crates failed"
      exit 1
   fi
}
