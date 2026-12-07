#!/usr/bin/env bash
# modules/06-sddm.sh — SDDM (greeter Wayland) + tema MangaLofi + sesi Umbriel
MODULE_DESC="SDDM + tema login MangaLofi"

THEME_DST=/usr/share/sddm/themes/mangalofi

_ensure_session_file() {
  if compgen -G "/usr/share/wayland-sessions/*umbriel*.desktop" >/dev/null; then
    log_ok "Sesi Umbriel sudah disediakan paket (/usr/share/wayland-sessions)"
    return 0
  fi
  log_warn "Paket umbriel tidak menyediakan entri sesi — membuat /usr/share/wayland-sessions/umbriel.desktop"
  deploy_file "$CONFIGS_DIR/sddm/umbriel.desktop" /usr/share/wayland-sessions/umbriel.desktop 644 root
}

# Pre-pilih sesi Umbriel + user ini pada login pertama
_default_session() {
  local st=/var/lib/sddm/state.conf sess tmp
  (( DRY_RUN )) && { log_info "dry-run: set sesi default SDDM = Umbriel"; return 0; }
  sess="$(compgen -G "/usr/share/wayland-sessions/*umbriel*.desktop" | head -n1 || true)"
  [[ -n "$sess" ]] || return 0
  if sudo test -s "$st"; then log_skip "state SDDM sudah ada (sesi terakhir dipertahankan)"; return 0; fi
  tmp="$(mktemp)"
  printf '[Last]\nSession=%s\nUser=%s\n' "$sess" "$USER" >"$tmp"
  sudo install -D -m 644 -o sddm -g sddm "$tmp" "$st" 2>/dev/null || sudo install -D -m 644 "$tmp" "$st"
  rm -f "$tmp"
  log_ok "Sesi default login pertama: $(basename "$sess")"
}

module_run() {
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" login
  ensure_wallpaper
  _ensure_session_file

  log_info "Menulis konfigurasi & tema SDDM"
  deploy_file "$CONFIGS_DIR/sddm/sddm.conf" /etc/sddm.conf.d/10-umbriel.conf 644 root
  deploy_tree "$CONFIGS_DIR/sddm/mangalofi" "$THEME_DST" 644 root
  deploy_raw  "$WALLPAPER_PATH" "$THEME_DST/background.png" 644 root

  if have restorecon; then run sudo restorecon -RF "$THEME_DST" /etc/sddm.conf.d || true; fi

  # --force: ganti symlink display-manager.service bila ada DM lain
  run sudo systemctl enable --force sddm.service
  _default_session
  log_ok "SDDM aktif — layar login MangaLofi muncul di boot berikutnya"
}
