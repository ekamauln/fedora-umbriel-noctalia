#!/usr/bin/env bash
# modules/05-portal.sh — xdg-desktop-portal (file picker = Luciole) + Brave pure-Wayland
MODULE_DESC="Portal (file picker Luciole) + Brave Wayland"

_portal_config() {
  if compgen -G "/usr/share/xdg-desktop-portal/*umbriel*portals.conf" >/dev/null; then
    log_ok "Config portal dari paket xdg-desktop-portal-umbriel dipakai (FileChooser: Luciole → GTK)"
    return 0
  fi
  log_warn "Config portal bawaan Umbriel tidak ditemukan — memasang fallback ke ~/.config/xdg-desktop-portal/."
  log_warn "Hapus file fallback itu bila nanti paket xdg-desktop-portal-umbriel dipasang (verify.sh akan mengingatkan)."
  deploy_file "$CONFIGS_DIR/portal/umbriel-portals.conf" "$CONFIG_HOME/xdg-desktop-portal/umbriel-portals.conf"
  deploy_file "$CONFIGS_DIR/portal/umbriel-portals.conf" "$CONFIG_HOME/xdg-desktop-portal/portals.conf"
}

_brave() {
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" browser

  # Wrapper: flag Wayland + portal file picker. Dipakai oleh Mod+B dan launcher.
  deploy_file "$CONFIGS_DIR/portal/brave-wrapper.sh" /usr/local/bin/brave 755 root

  # Override entri .desktop di level user supaya launcher Noctalia juga memakai wrapper.
  local sys_desktop=/usr/share/applications/brave-browser.desktop
  if (( DRY_RUN )); then
    log_info "dry-run: override $DATA_HOME/applications/brave-browser.desktop"
  elif [[ -f "$sys_desktop" ]]; then
    local tmp; tmp="$(mktemp)"
    sed -E 's|^Exec=[^ ]+|Exec=/usr/local/bin/brave|' "$sys_desktop" >"$tmp"
    deploy_raw "$tmp" "$DATA_HOME/applications/brave-browser.desktop" 644
    rm -f "$tmp"
    run xdg-mime default brave-browser.desktop x-scheme-handler/http x-scheme-handler/https text/html
  else
    log_warn "$sys_desktop tidak ditemukan — lewati override launcher Brave."
  fi
}

module_run() {
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" portal
  _portal_config
  _brave
}
