#!/usr/bin/env bash
# =============================================================================
# fedora-umbriel-noctalia — installer Umbriel + Noctalia v5 untuk Fedora 45
# Jalankan sebagai USER BIASA (punya sudo), bukan root:  ./install.sh
# =============================================================================
set -Eeuo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PROJECT_ROOT
# shellcheck source=scripts/common.sh
source "$PROJECT_ROOT/scripts/common.sh"
# shellcheck source=scripts/detect.sh
source "$PROJECT_ROOT/scripts/detect.sh"
# shellcheck source=scripts/packages.sh
source "$PROJECT_ROOT/scripts/packages.sh"
# shellcheck source=scripts/backup.sh
source "$PROJECT_ROOT/scripts/backup.sh"
# shellcheck source=scripts/verify.sh
source "$PROJECT_ROOT/scripts/verify.sh"

ONLY=""; SKIP=""; REBOOT=0

usage() {
  cat <<USAGE
Pemakaian: ./install.sh [opsi]

  -y, --yes            jangan tanya konfirmasi
  -n, --dry-run        tampilkan apa yang akan dilakukan, tanpa mengubah apa pun
      --with-optional  pasang juga packages/optional.txt (btop, ripgrep, mpv, …)
      --no-xwayland    Wayland murni: matikan XWayland (default: AKTIF — app X11/xcb seperti Navicat & Steam butuh ini)
      --with-xwayland  (sudah default; dipertahankan untuk kompatibilitas)
      --no-upgrade     lewati 'dnf upgrade' penuh di awal
      --gpu NAMA       auto (default) | amd | intel | nvidia
      --with-steam     pasang Steam (RPM Fusion) + pustaka 32-bit; otomatis mengaktifkan XWayland
      --allow-secureboot  lanjut meski Secure Boot aktif (modul NVIDIA harus kamu tanda tangani sendiri)
      --only LIST      hanya modul tertentu, mis. --only 3,4  atau  --only 6
      --skip LIST      lewati modul tertentu, mis. --skip 6
      --reboot         reboot otomatis setelah selesai
  -h, --help           bantuan ini

Modul: 01 system · 02 repositories · 03 umbriel · 04 noctalia · 05 portal
       06 sddm · 07 luciole · 08 terminal · 09 theming · 10 gpu · 11 monitors
Log  : ${LOG_FILE}
USAGE
}

while (( $# )); do
  case "$1" in
    -y|--yes) ASSUME_YES=1 ;;
    -n|--dry-run) DRY_RUN=1 ;;
    --with-optional) WITH_OPTIONAL=1 ;;
    --with-xwayland) UMBRIEL_XWAYLAND=true ;;
    --no-xwayland) UMBRIEL_XWAYLAND=false ;;
    --no-upgrade) NO_UPGRADE=1 ;;
    --gpu) GPU_CHOICE="${2:?--gpu butuh nilai}"; shift ;;
    --with-steam) WITH_STEAM=1 ;;
    --allow-secureboot) ALLOW_SECUREBOOT=1 ;;
    --only) ONLY="${2:?--only butuh nilai}"; shift ;;
    --skip) SKIP="${2:?--skip butuh nilai}"; shift ;;
    --reboot) REBOOT=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Opsi tidak dikenal: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

# Steam (client & Proton) memakai X11 → butuh XWayland.
_apply_implied_flags() {
  if (( WITH_STEAM )) && [[ "$UMBRIEL_XWAYLAND" != true ]]; then
    UMBRIEL_XWAYLAND=true
    log_warn "--with-steam bertentangan dengan --no-xwayland: XWayland tetap diaktifkan (Steam butuh X11)."
  fi
}

_in_list() { # <angka> <daftar,koma>
  local n="$1" item
  IFS=',' read -ra items <<<"$2"
  for item in "${items[@]}"; do [[ -n "$item" ]] && (( 10#$item == n )) && return 0; done
  return 1
}
module_selected() {
  local n="$1"
  if [[ -n "$ONLY" ]]; then _in_list "$n" "$ONLY" || return 1; fi
  if [[ -n "$SKIP" ]] && _in_list "$n" "$SKIP"; then return 1; fi
  return 0
}

on_error() {
  local rc=$? line="${1:-?}"
  log_err "Gagal (kode $rc) pada baris $line: $BASH_COMMAND"
  log_err "Detail lengkap: $LOG_FILE"
  log_err "Script aman dijalankan ulang — langkah yang sudah selesai akan dilewati."
}
trap 'on_error $LINENO' ERR
trap stop_sudo_keepalive EXIT

main() {
  init_logging "install $*"
  printf '%s\n  fedora-umbriel-noctalia · MangaLofi\n%s\n' "${C_BOLD}${C_AMBER}" "${C_RESET}"
  detect_system
  print_detected
  (( DRY_RUN )) && log_warn "MODE DRY-RUN — tidak ada perubahan yang ditulis."
  gpu_preflight
  _apply_implied_flags
  log_info "XWayland: $UMBRIEL_XWAYLAND   paket opsional: $( ((WITH_OPTIONAL)) && echo ya || echo tidak )"

  if (( ! DRY_RUN )); then
    confirm "Pasang Umbriel + Noctalia di mesin ini? Config lama dibackup otomatis." || die "Dibatalkan."
  fi
  require_sudo

  local f num n
  for f in "$PROJECT_ROOT"/modules/[0-9][0-9]-*.sh; do
    num="${f##*/}"; num="${num%%-*}"; n=$((10#$num))
    module_selected "$n" || { log_skip "modul $num dilewati"; continue; }
    unset -f module_run; MODULE_DESC=""
    # shellcheck disable=SC1090
    source "$f"
    log_step "[$num] $MODULE_DESC"
    module_run
  done

  if (( DRY_RUN )); then
    log_ok "Dry-run selesai."; return 0
  fi

  verify_all || log_warn "Ada pemeriksaan yang gagal — lihat daftar di atas."

  cat <<DONE

${C_BOLD}${C_AMBER}Selesai.${C_RESET} Langkah berikutnya:
  1. Reboot. Layar login SDDM (MangaLofi) muncul; sesi Umbriel sudah terpilih.
  2. Dual-monitor: ./monitors.sh list → ./monitors.sh swap  (Umbriel)  &  ./monitors.sh greeter <connector>  (SDDM)
  3. Keybind: Mod+Shift+Escape membuka cheatsheet. Pengaturan Noctalia: Mod+Shift+S
  4. Backup config lama : ${BACKUP_ROOT}
  5. Verifikasi ulang   : ./scripts/verify.sh
$( [[ "$GPU_DRIVER" == nvidia ]] && echo "  6. NVIDIA: setelah reboot jalankan  nvidia-smi  (harus menampilkan GPU-mu)" )
DONE
  if (( REBOOT )) || confirm "Reboot sekarang?"; then sudo systemctl reboot; fi
}

main "$@"
