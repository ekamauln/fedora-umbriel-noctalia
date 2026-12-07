#!/usr/bin/env bash
# modules/01-system.sh — preflight, tuning dnf, sistem dasar, audio, grafis, font
MODULE_DESC="Sistem dasar (preflight, dnf, audio, grafis, font)"

_preflight() {
  if [[ "${UMBRIEL_INSTALL_SKIP_PREFLIGHT:-0}" == 1 ]]; then
    log_warn "preflight dilewati (UMBRIEL_INSTALL_SKIP_PREFLIGHT=1)"; return 0
  fi
  (( EUID != 0 )) || die "Jangan jalankan sebagai root. Jalankan sebagai user biasa yang punya sudo — config ditulis ke \$HOME user tersebut."
  [[ "$OS_ID" == fedora ]] || die "Script ini khusus Fedora (terdeteksi: ${OS_ID:-?})."
  if [[ "$OS_VERSION_ID" != 45 ]]; then
    log_warn "Target script ini Fedora 45, sistem kamu Fedora ${OS_VERSION_ID:-?}."
    confirm "Tetap lanjut?" || die "Dibatalkan."
  fi
  case "$ARCH" in x86_64|aarch64) ;; *) die "Arsitektur $ARCH tidak didukung (paket Terra: x86_64/aarch64).";; esac
  have sudo || die "sudo tidak ada. Sebagai root: dnf install sudo && usermod -aG wheel $USER"
  have dnf  || die "dnf tidak ditemukan."
  curl -fsS --max-time 15 -o /dev/null https://mirrors.fedoraproject.org/ 2>/dev/null \
    || getent hosts fedoraproject.org >/dev/null 2>&1 \
    || die "Tidak ada koneksi internet. Sambungkan jaringan dulu (nmcli / nmtui)."
  log_ok "preflight lulus"
}

module_run() {
  _preflight

  log_info "Tuning dnf (unduh paralel)"
  deploy_file "$CONFIGS_DIR/system/dnf-umbriel.conf" /etc/dnf/libdnf5.conf.d/20-fedora-umbriel.conf 644 root

  if (( NO_UPGRADE )); then
    log_skip "dnf upgrade dilewati (--no-upgrade)"
  else
    log_info "Memperbarui sistem (dnf upgrade)…"
    run_visible sudo dnf upgrade -y --refresh
  fi

  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" base
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" audio
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" graphics
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" fonts

  if [[ " $GPU_VENDORS " == *" nvidia "* ]]; then
    log_warn "GPU NVIDIA terdeteksi. Driver proprietary (RPM Fusion/akmod-nvidia) TIDAK dipasang otomatis."
    log_warn "Umbriel (wlroots) berjalan dengan nouveau/nvk; untuk driver proprietary ikuti panduan RPM Fusion secara manual."
  fi

  log_info "Mengaktifkan layanan dasar"
  local svc
  for svc in NetworkManager bluetooth power-profiles-daemon; do
    if systemctl list-unit-files "$svc.service" >/dev/null 2>&1 && ! systemctl is-enabled "$svc.service" >/dev/null 2>&1; then
      run sudo systemctl enable "$svc.service"
    fi
  done
  run sudo systemctl set-default graphical.target

  if have xdg-user-dirs-update && [[ ! -d "$HOME/Pictures" ]]; then
    run xdg-user-dirs-update
  fi
  (( DRY_RUN )) || mkdir -p "$HOME/Pictures/Wallpapers" "$HOME/Pictures/Screenshots"
  log_ok "sistem dasar siap"
}
