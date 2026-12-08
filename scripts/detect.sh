#!/usr/bin/env bash
# =============================================================================
# scripts/detect.sh — deteksi lingkungan (OS, arsitektur, GPU, VM, laptop)
# =============================================================================
[[ -n "${_FUN_DETECT_LOADED:-}" ]] && return 0
_FUN_DETECT_LOADED=1

OS_ID=""; OS_VERSION_ID=""; OS_NAME=""; ARCH=""
GPU_VENDORS=""; IS_VM=0; IS_LAPTOP=0; HAS_UEFI=0

detect_system() {
  if [[ -r /etc/os-release ]]; then
    OS_ID="$(. /etc/os-release && echo "${ID:-}")"
    OS_VERSION_ID="$(. /etc/os-release && echo "${VERSION_ID:-}")"
    OS_NAME="$(. /etc/os-release && echo "${PRETTY_NAME:-}")"
  fi
  ARCH="$(uname -m)"
  if [[ -d /sys/firmware/efi ]]; then HAS_UEFI=1; fi

  # GPU via sysfs (tanpa pciutils)
  local v vendor seen=""
  for v in /sys/class/drm/card*/device/vendor; do
    [[ -r "$v" ]] || continue
    case "$(<"$v")" in
      0x1002) vendor=amd ;;
      0x8086) vendor=intel ;;
      0x10de) vendor=nvidia ;;
      *)      vendor=other ;;
    esac
    [[ " $seen " == *" $vendor "* ]] || seen+="${seen:+ }$vendor"
  done
  GPU_VENDORS="${seen:-unknown}"

  if have systemd-detect-virt && systemd-detect-virt -q 2>/dev/null; then IS_VM=1; fi
  if compgen -G "/sys/class/power_supply/BAT*" >/dev/null; then IS_LAPTOP=1; fi
}

print_detected() {
  local vm="fisik" kind="desktop" fw="BIOS"
  (( IS_VM )) && vm="virtual machine"
  (( IS_LAPTOP )) && kind="laptop"
  (( HAS_UEFI )) && fw="UEFI"
  log_info "OS      : ${OS_NAME:-?} ($ARCH)"
  log_info "GPU     : $GPU_VENDORS"
  log_info "Mesin   : $vm, $kind, $fw"
}

# ── GPU: pilih driver (auto → dari hasil deteksi) ────────────────────────────
resolve_gpu() {
  case "$GPU_CHOICE" in
    amd|intel|nvidia) GPU_DRIVER="$GPU_CHOICE" ;;
    auto)
      # Hybrid (mis. laptop AMD/Intel + NVIDIA): NVIDIA didahulukan karena butuh driver tambahan.
      if   [[ " $GPU_VENDORS " == *" nvidia "* ]]; then GPU_DRIVER=nvidia
      elif [[ " $GPU_VENDORS " == *" amd "*    ]]; then GPU_DRIVER=amd
      elif [[ " $GPU_VENDORS " == *" intel "*  ]]; then GPU_DRIVER=intel
      else GPU_DRIVER=none; fi ;;
    *) die "Nilai --gpu tidak valid: '$GPU_CHOICE' (pilih: auto, amd, intel, nvidia)" ;;
  esac
}

# Secure Boot aktif? (0 = aktif). Baca langsung dari efivars; fallback ke mokutil.
secure_boot_enabled() {
  local f
  f="$(compgen -G '/sys/firmware/efi/efivars/SecureBoot-*' | head -n1 || true)"
  if [[ -n "$f" ]]; then
    [[ "$(od -An -t u1 -j4 -N1 "$f" 2>/dev/null | tr -d ' ')" == 1 ]]
    return
  fi
  if have mokutil; then local sb; sb="$(mokutil --sb-state 2>/dev/null || true)"; [[ "$sb" == *"SecureBoot enabled"* ]]; return; fi
  return 1
}

# Dijalankan SEBELUM modul apa pun, supaya gagal cepat dan tidak meninggalkan layar hitam.
gpu_preflight() {
  resolve_gpu
  log_info "Driver GPU: $GPU_DRIVER  (--gpu $GPU_CHOICE, terdeteksi: $GPU_VENDORS)"
  if [[ "$GPU_DRIVER" == nvidia ]]; then
    if [[ "$GPU_CHOICE" == nvidia && " $GPU_VENDORS " != *" nvidia "* ]]; then
      log_warn "--gpu nvidia dipilih, tetapi tidak ada GPU NVIDIA terdeteksi di mesin ini."
      confirm "Tetap pasang driver NVIDIA?" || die "Dibatalkan."
    fi
    if secure_boot_enabled; then
      if (( ALLOW_SECUREBOOT )); then
        log_warn "Secure Boot AKTIF. Modul NVIDIA harus ditandatangani & di-enroll lewat MOK, kalau tidak layar akan hitam."
      else
        die "Secure Boot AKTIF — driver NVIDIA (akmod) tidak akan dimuat tanpa modul bertanda tangan, hasilnya layar hitam.
   Pilih salah satu:
     1) Matikan Secure Boot di firmware UEFI, lalu jalankan ulang.
     2) Siapkan penandatanganan modul (https://rpmfusion.org/Howto/Secure%20Boot):
          sudo dnf install kmodtool akmods mokutil openssl
          sudo kmodgenca -a && sudo mokutil --import /etc/pki/akmods/certs/public_key.der
        reboot, enroll key di layar MOK, lalu jalankan ulang dengan --allow-secureboot."
      fi
    fi
  fi
}
