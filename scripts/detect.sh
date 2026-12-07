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
