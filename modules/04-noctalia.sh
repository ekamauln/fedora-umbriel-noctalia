#!/usr/bin/env bash
# modules/04-noctalia.sh — shell Noctalia v5 + palet MangaLofi
MODULE_DESC="Noctalia v5 (shell) + palet MangaLofi"

module_run() {
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" noctalia

  log_info "Menulis konfigurasi Noctalia → $CONFIG_HOME/noctalia/"
  deploy_file "$CONFIGS_DIR/noctalia/config.toml"             "$CONFIG_HOME/noctalia/config.toml"
  deploy_file "$CONFIGS_DIR/noctalia/palettes/MangaLofi.json" "$CONFIG_HOME/noctalia/palettes/MangaLofi.json"

  # Noctalia dijalankan dari Umbriel (general.autostart = ["noctalia"]).
  if systemctl --user cat noctalia.service >/dev/null 2>&1; then
    log_warn "Ada unit systemd user noctalia.service. Jangan di-enable bersamaan dengan autostart Umbriel (dobel proses)."
  fi
  log_ok "Noctalia siap — pengaturan lanjut (bar, dock, widget) lewat GUI: Mod+Shift+S"
}
