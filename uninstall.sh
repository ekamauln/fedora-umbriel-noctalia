#!/usr/bin/env bash
# =============================================================================
# uninstall.sh — kembalikan config ke kondisi sebelum install
#   ./uninstall.sh              : pulihkan/hapus file config yang ditulis installer
#   ./uninstall.sh --packages   : + hapus paket Umbriel/Noctalia/Luciole (BUKAN sddm/kitty/fish/brave)
#   ./uninstall.sh --disable-sddm : + nonaktifkan SDDM
# Paket sistem umum (NetworkManager, pipewire, dll.) tidak pernah dihapus.
# =============================================================================
set -Eeuo pipefail
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; export PROJECT_ROOT
# shellcheck source=scripts/common.sh
source "$PROJECT_ROOT/scripts/common.sh"
# shellcheck source=scripts/packages.sh
source "$PROJECT_ROOT/scripts/packages.sh"
# shellcheck source=scripts/backup.sh
source "$PROJECT_ROOT/scripts/backup.sh"

REMOVE_PKGS=0; DISABLE_SDDM=0
while (( $# )); do
  case "$1" in
    -y|--yes) ASSUME_YES=1 ;;
    -n|--dry-run) DRY_RUN=1 ;;
    --packages) REMOVE_PKGS=1 ;;
    --disable-sddm) DISABLE_SDDM=1 ;;
    -h|--help) sed -n '2,10p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "Opsi tidak dikenal: $1" ;;
  esac
  shift
done

init_logging "uninstall"
(( EUID != 0 )) || die "Jalankan sebagai user biasa, bukan root."
confirm "Kembalikan semua config yang ditulis installer?" || die "Dibatalkan."
require_sudo

log_step "Memulihkan file"
if (( DRY_RUN )); then log_info "dry-run: restore_all dari $MANIFEST"; else restore_all; fi

if [[ -f "$DATA_DIR/prev-shell" ]] && (( ! DRY_RUN )); then
  prev="$(<"$DATA_DIR/prev-shell")"
  if [[ -x "$prev" ]]; then sudo usermod -s "$prev" "$USER" && log_ok "login shell dikembalikan: $prev"; fi
  rm -f "$DATA_DIR/prev-shell"
fi

if (( DISABLE_SDDM )); then run sudo systemctl disable sddm.service; log_ok "SDDM dinonaktifkan"; fi

if (( REMOVE_PKGS )); then
  log_step "Menghapus paket"
  run_visible sudo dnf remove -y umbriel-nightly luciole-nightly noctalia 'xdg-desktop-portal-umbriel*' || true
fi
log_ok "Selesai. Backup lama tetap ada di $BACKUP_ROOT"
