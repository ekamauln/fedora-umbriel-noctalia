#!/usr/bin/env bash
# modules/08-terminal.sh — kitty + fish + starship
MODULE_DESC="Terminal (kitty, fish, starship)"

module_run() {
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" terminal

  deploy_file "$CONFIGS_DIR/kitty/kitty.conf"       "$CONFIG_HOME/kitty/kitty.conf"
  deploy_file "$CONFIGS_DIR/fish/config.fish"       "$CONFIG_HOME/fish/config.fish"
  deploy_file "$CONFIGS_DIR/starship/starship.toml" "$CONFIG_HOME/starship.toml"
  # xdg-terminal-exec (dipakai aksi "buka di terminal" Luciole) → kitty
  deploy_file "$CONFIGS_DIR/kitty/xdg-terminals.list" "$CONFIG_HOME/xdg-terminals.list"

  # Login shell → fish (simpan shell lama untuk uninstall)
  local fish_bin current
  fish_bin="$(command -v fish || echo /usr/bin/fish)"
  current="$(getent passwd "$USER" | cut -d: -f7)"
  if [[ "$current" == "$fish_bin" || "$current" == */fish ]]; then
    log_skip "login shell sudah fish"
  else
    if (( ! DRY_RUN )); then
      mkdir -p "$DATA_DIR"
      [[ -f "$DATA_DIR/prev-shell" ]] || printf '%s\n' "$current" >"$DATA_DIR/prev-shell"
      grep -qx "$fish_bin" /etc/shells || echo "$fish_bin" | sudo tee -a /etc/shells >/dev/null
    fi
    run sudo usermod -s "$fish_bin" "$USER"
    log_ok "login shell → fish (berlaku di login berikutnya)"
  fi
}
