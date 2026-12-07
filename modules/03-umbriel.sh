#!/usr/bin/env bash
# modules/03-umbriel.sh — compositor Umbriel + config + keybind (hasil konversi dari niri)
MODULE_DESC="Umbriel (compositor, keybind niri → Umbriel)"

module_run() {
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" umbriel

  # Portal Umbriel (screen share & screenshot portal). Nama paket di Terra bisa
  # berbeda antar-build, jadi pilih yang tersedia.
  if ! pkg_install_one_of xdg-desktop-portal-umbriel-nightly xdg-desktop-portal-umbriel xdg-desktop-portal-umbriel-git; then
    log_warn "Paket xdg-desktop-portal-umbriel tidak ditemukan di repo. Screen share lewat portal belum akan jalan."
    log_warn "Cek: dnf search umbriel   — lalu pasang manual paket portal-nya."
  fi

  if [[ "$UMBRIEL_XWAYLAND" == true ]]; then
    log_info "XWayland diaktifkan (--with-xwayland): memasang xwayland-satellite"
    pkg_install_section "$PACKAGES_DIR/fedora-45.txt" xwayland
  else
    log_info "Mode Wayland murni: XWayland dimatikan (general.xwayland = false). Aktifkan dengan --with-xwayland."
  fi

  ensure_cursor_theme

  log_info "Menulis konfigurasi Umbriel → $CONFIG_HOME/umbriel/"
  deploy_file "$CONFIGS_DIR/umbriel/config.toml"   "$CONFIG_HOME/umbriel/config.toml"
  deploy_file "$CONFIGS_DIR/umbriel/keybinds.toml" "$CONFIG_HOME/umbriel/keybinds.toml"
  deploy_file "$CONFIGS_DIR/umbriel/rules.toml"    "$CONFIG_HOME/umbriel/rules.toml"
  deploy_file "$CONFIGS_DIR/umbriel/50-umbriel-wayland.conf" "$CONFIG_HOME/environment.d/50-umbriel-wayland.conf"

  if (( ! DRY_RUN )) && have umbriel; then
    local out
    if out="$(umbriel config validate 2>&1)" || out="$(umbriel validate 2>&1)"; then
      log_ok "umbriel config validate: OK"
    else
      log_warn "umbriel config validate melaporkan masalah (skema nightly mungkin berubah):"
      printf '%s\n' "$out" | sed 's/^/      /' >&2
      _log_file "$out"
    fi
  fi
}
