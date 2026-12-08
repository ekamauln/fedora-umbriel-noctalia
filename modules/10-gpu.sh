#!/usr/bin/env bash
# modules/10-gpu.sh — driver GPU (--gpu) dan Steam (--with-steam). Dijalankan terakhir
# supaya build modul kernel NVIDIA selesai & terverifikasi sebelum reboot.
MODULE_DESC="GPU (driver: ${GPU_DRIVER:-auto}) + Steam opsional"

_ensure_rpmfusion() {
  if pkg_installed rpmfusion-free-release && pkg_installed rpmfusion-nonfree-release; then
    log_skip "RPM Fusion sudah aktif"; return 0
  fi
  log_info "Mengaktifkan RPM Fusion (free + nonfree)"
  run_visible sudo dnf install -y \
    "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${OS_VERSION_ID}.noarch.rpm" \
    "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-${OS_VERSION_ID}.noarch.rpm" \
    || die "Gagal mengaktifkan RPM Fusion."
}

_newest_kernel() { rpm -q kernel-core --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' 2>/dev/null | sort -V | tail -n1; }

_gpu_nvidia() {
  _ensure_rpmfusion
  # !akmod-nvidia, !xorg-x11-drv-nvidia-cuda (nvidia-smi + NVENC/NVDEC — BUKAN CUDA toolkit), libva-nvidia-driver
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" nvidia

  deploy_file "$CONFIGS_DIR/system/60-gpu-nvidia.conf" "$CONFIG_HOME/environment.d/60-gpu-nvidia.conf"

  if (( DRY_RUN )); then
    log_info "dry-run: build akmod untuk kernel terbaru, dracut, grubby (nvidia-drm.modeset=1), verifikasi modinfo"
    return 0
  fi

  local kver; kver="$(_newest_kernel)"
  [[ -n "$kver" ]] || die "kernel-core tidak ditemukan."
  log_info "Kernel target (terbaru terpasang): $kver"

  # Biasanya sudah ikut terpasang sebagai dependensi akmod-nvidia. Sintaks "provide == versi"
  # milik dnf4 tidak diterima dnf5, jadi pakai nama paket konkret.
  if rpm -q --quiet "kernel-devel-$kver"; then
    log_skip "kernel-devel-$kver sudah terpasang"
  else
    run_visible sudo dnf install -y "kernel-devel-$kver" || die "Gagal memasang kernel-devel-$kver."
  fi

  if modinfo -k "$kver" -F version nvidia >/dev/null 2>&1; then
    log_skip "modul nvidia untuk $kver sudah ada"
  else
    log_info "Membangun modul kernel NVIDIA (beberapa menit)…"
    run_visible sudo akmods --force --kernels "$kver" || true
  fi

  local ver
  if ! ver="$(modinfo -k "$kver" -F version nvidia 2>/dev/null)" || [[ -z "$ver" ]]; then
    log_err "Modul nvidia untuk kernel $kver TIDAK terbentuk. JANGAN reboot dulu."
    log_err "Lihat log build: ls /var/cache/akmods/nvidia/*.failed.log  (atau journalctl -u akmods)"
    die "Build modul NVIDIA gagal."
  fi
  log_ok "modul nvidia $ver terbangun untuk kernel $kver"

  run sudo dracut --force --kver "$kver" || log_warn "dracut gagal — modul tetap akan dimuat dari rootfs."
  run sudo grubby --update-kernel=ALL \
    --args="rd.driver.blacklist=nouveau modprobe.blacklist=nouveau nvidia-drm.modeset=1" \
    || log_warn "grubby gagal — tambahkan manual: nvidia-drm.modeset=1 ke kernel args."
  log_ok "kernel args: nvidia-drm.modeset=1, nouveau di-blacklist"
}

_gpu_steam() {
  _ensure_rpmfusion
  pkg_install_section "$PACKAGES_DIR/fedora-45.txt" steam
  if [[ "$GPU_DRIVER" == nvidia ]]; then pkg_install_section "$PACKAGES_DIR/fedora-45.txt" steam-nvidia; fi
  log_ok "Steam terpasang (berjalan lewat XWayland — aktif otomatis karena --with-steam)"
}

module_run() {
  case "$GPU_DRIVER" in
    nvidia) _gpu_nvidia ;;
    amd)    log_ok "AMD: driver Mesa (RADV/radeonsi) sudah terpasang di modul 01 — tidak perlu paket tambahan" ;;
    intel)  log_ok "Intel: driver Mesa sudah terpasang di modul 01 — tidak perlu paket tambahan" ;;
    *)      log_warn "GPU tidak dikenali — memakai driver Mesa generik. Paksa dengan --gpu amd|intel|nvidia." ;;
  esac
  if (( WITH_STEAM )); then _gpu_steam; fi
}
