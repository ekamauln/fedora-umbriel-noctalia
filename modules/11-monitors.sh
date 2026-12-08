#!/usr/bin/env bash
# modules/11-monitors.sh — alat layout monitor (wlr-randr, wdisplays) + hook config
MODULE_DESC="Monitor (wlr-randr, wdisplays, helper ./monitors.sh)"

module_run() {
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" monitors
  log_ok "Atur layout setelah login pertama:  ./monitors.sh list  →  ./monitors.sh arrange <kiri> <kanan>"
}
