#!/usr/bin/env bash
# modules/09-theming.sh — font, fontconfig, wallpaper, GTK dark (tema MangaLofi)
MODULE_DESC="Tema MangaLofi (font, wallpaper, GTK)"

GF_RAW="https://github.com/google/fonts/raw/main/ofl"

_ensure_font() { # <pola fc-list> <url> <tujuan>
  if fc-list 2>/dev/null | grep -qi "$1"; then log_skip "font '$1' sudah ada"; return 0; fi
  log_info "Mengunduh font $1…"
  if download_font "$2" "$3"; then log_ok "font $1 terpasang di $(dirname "$3")"
  else log_warn "Gagal mengunduh font $1 — UI akan memakai font cadangan."; fi
}

module_run() {
  _ensure_font "JetBrains Mono" \
    "$GF_RAW/jetbrainsmono/JetBrainsMono%5Bwght%5D.ttf" \
    /usr/local/share/fonts/jetbrains-mono/JetBrainsMono-Variable.ttf
  _ensure_font "Plus Jakarta Sans" \
    "$GF_RAW/plusjakartasans/PlusJakartaSans%5Bwght%5D.ttf" \
    /usr/local/share/fonts/plus-jakarta-sans/PlusJakartaSans-Variable.ttf

  if (( ! DRY_RUN )) && [[ -d /usr/local/share/fonts ]] && have restorecon; then
    run sudo restorecon -RF /usr/local/share/fonts || true
  fi

  deploy_file "$CONFIGS_DIR/system/fonts.conf" "$CONFIG_HOME/fontconfig/fonts.conf"
  run fc-cache -f

  ensure_wallpaper
  (( DRY_RUN )) || mkdir -p "$HOME/Pictures/Wallpapers"
  deploy_raw "$WALLPAPER_PATH" "$HOME/Pictures/Wallpapers/$WALLPAPER_NAME" 644

  ensure_cursor_theme
  deploy_file "$CONFIGS_DIR/gtk/settings.ini" "$CONFIG_HOME/gtk-3.0/settings.ini"
  deploy_file "$CONFIGS_DIR/gtk/settings.ini" "$CONFIG_HOME/gtk-4.0/settings.ini"

  if [[ "${WITH_OPTIONAL:-0}" == 1 ]]; then
    pkg_install_section "$PACKAGES_DIR/optional.txt" cli
    pkg_install_section "$PACKAGES_DIR/optional.txt" media
    pkg_install_section "$PACKAGES_DIR/optional.txt" system
  fi
  log_ok "tema MangaLofi terpasang"
}
