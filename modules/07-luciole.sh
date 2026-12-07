#!/usr/bin/env bash
# modules/07-luciole.sh — file manager Luciole
MODULE_DESC="Luciole (file manager)"

module_run() {
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" luciole

  deploy_file "$CONFIGS_DIR/luciole/config.toml" "$CONFIG_HOME/luciole/config.toml"

  # Jadikan Luciole pembuka folder default (Mod+E juga memanggilnya langsung).
  if (( ! DRY_RUN )); then
    local desk
    desk="$(find /usr/share/applications /usr/local/share/applications -maxdepth 1 -iname '*luciole*.desktop' ! -iname '*chooser*' -printf '%f\n' 2>/dev/null | head -n1 || true)"
    if [[ -n "$desk" ]]; then
      run xdg-mime default "$desk" inode/directory
      log_ok "Pembuka folder default = $desk"
    else
      log_warn "Entri .desktop Luciole tidak ditemukan; lewati pengaturan pembuka folder default."
    fi
  fi
}
