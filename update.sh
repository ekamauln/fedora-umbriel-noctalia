#!/usr/bin/env bash
# =============================================================================
# update.sh — perbarui stack Umbriel (Terra nightly) & validasi config
#   ./update.sh             : dnf upgrade paket inti + umbriel config validate
#   ./update.sh --redeploy  : + tulis ulang config dari repo ini (yang berubah dibackup)
#   ./update.sh --system    : upgrade seluruh sistem, bukan hanya paket inti
# =============================================================================
set -Eeuo pipefail
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; export PROJECT_ROOT
# shellcheck source=scripts/common.sh
source "$PROJECT_ROOT/scripts/common.sh"
# shellcheck source=scripts/packages.sh
source "$PROJECT_ROOT/scripts/packages.sh"

REDEPLOY=0; FULL=0
while (( $# )); do
  case "$1" in
    -y|--yes) ASSUME_YES=1 ;;
    --redeploy) REDEPLOY=1 ;;
    --system) FULL=1 ;;
    -h|--help) sed -n '2,7p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "Opsi tidak dikenal: $1" ;;
  esac
  shift
done

init_logging "update"
(( EUID != 0 )) || die "Jalankan sebagai user biasa, bukan root."
require_sudo

log_step "Memperbarui paket"
if (( FULL )); then
  run_visible sudo dnf upgrade -y --refresh
else
  inst=()
  for p in "${STACK_PACKAGES[@]}"; do pkg_installed "$p" && inst+=("$p"); done
  run_visible sudo dnf upgrade -y --refresh "${inst[@]}" 'xdg-desktop-portal-umbriel*' || true
fi

# Bila paket portal Umbriel kini membawa config sendiri, buang fallback buatan installer.
cfg="${XDG_CONFIG_HOME:-$HOME/.config}/xdg-desktop-portal"
if compgen -G "/usr/share/xdg-desktop-portal/*umbriel*portals.conf" >/dev/null && [[ -f "$cfg/umbriel-portals.conf" ]]; then
  if grep -q '^# FALLBACK' "$cfg/umbriel-portals.conf"; then
    rm -f "$cfg/umbriel-portals.conf" "$cfg/portals.conf"
    log_ok "Config portal fallback dihapus (paket menyediakan sendiri)"
  fi
fi

if (( REDEPLOY )); then
  log_step "Menulis ulang config"
  # shellcheck source=scripts/detect.sh
  source "$PROJECT_ROOT/scripts/detect.sh"
  # shellcheck source=scripts/backup.sh
  source "$PROJECT_ROOT/scripts/backup.sh"
  detect_system
  NO_UPGRADE=1 "$PROJECT_ROOT/install.sh" --yes --no-upgrade --only 3,4,5,7,8,9
fi

log_step "Validasi"
if have umbriel; then
  if umbriel config validate || umbriel validate; then log_ok "config Umbriel valid"
  else log_warn "config Umbriel bermasalah setelah update — skema nightly mungkin berubah"; fi
fi
rpm -q umbriel-nightly luciole-nightly noctalia 2>/dev/null || true
log_info "Restart sesi (logout/login) agar compositor baru dipakai."
