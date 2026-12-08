#!/usr/bin/env bash
# =============================================================================
# scripts/verify.sh — cek hasil instalasi (bisa dijalankan sendiri kapan saja)
#   ./scripts/verify.sh
# =============================================================================
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -uo pipefail
  PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
  export PROJECT_ROOT
  # shellcheck source=scripts/common.sh
  source "$PROJECT_ROOT/scripts/common.sh"
  # shellcheck source=scripts/detect.sh
  source "$PROJECT_ROOT/scripts/detect.sh"
  # shellcheck source=scripts/packages.sh
  source "$PROJECT_ROOT/scripts/packages.sh"
  STANDALONE_VERIFY=1
fi

V_PASS=0; V_WARN=0; V_FAIL=0

_v_pass() { V_PASS=$((V_PASS + 1)); log_ok "$1"; }
_v_warn() { V_WARN=$((V_WARN + 1)); log_warn "$1"; }
_v_fail() { V_FAIL=$((V_FAIL + 1)); log_err  "$1"; }

# v_cmd <perintah> [fatal|warn]
v_cmd() {
  if have "$1"; then _v_pass "perintah '$1' tersedia"
  elif [[ "${2:-fatal}" == warn ]]; then _v_warn "perintah '$1' tidak ditemukan"
  else _v_fail "perintah '$1' tidak ditemukan"; fi
}

v_file() { # path label [warn]
  if [[ -s "$1" ]]; then _v_pass "$2"
  elif [[ "${3:-}" == warn ]]; then _v_warn "$2 — tidak ada: $1"
  else _v_fail "$2 — tidak ada: $1"; fi
}

v_toml() { # file
  [[ -f "$1" ]] || { _v_fail "TOML tidak ada: $1"; return; }
  if ! have python3; then _v_warn "python3 tidak ada, lewati cek sintaks $1"; return; fi
  if python3 - "$1" <<'PY' 2>/dev/null
import sys, tomllib
with open(sys.argv[1], "rb") as f:
    tomllib.load(f)
PY
  then _v_pass "sintaks TOML valid: ${1/#$HOME/~}"
  else _v_fail "sintaks TOML rusak: $1"; fi
}

verify_all() {
  local f svc cfg="${XDG_CONFIG_HOME:-$HOME/.config}"

  log_step "Verifikasi — program"
  for f in umbriel noctalia luciole kitty fish starship brave-browser; do v_cmd "$f"; done
  v_cmd brave warn
  v_cmd sddm

  log_step "Verifikasi — sesi & login manager"
  if compgen -G "/usr/share/wayland-sessions/*umbriel*.desktop" >/dev/null; then
    _v_pass "sesi Wayland Umbriel terdaftar untuk SDDM"
  else _v_fail "tidak ada /usr/share/wayland-sessions/*umbriel*.desktop"; fi
  if systemctl is-enabled sddm.service >/dev/null 2>&1; then _v_pass "sddm.service aktif saat boot"
  else _v_fail "sddm.service belum di-enable"; fi
  if [[ "$(systemctl get-default 2>/dev/null)" == graphical.target ]]; then _v_pass "default target = graphical"
  else _v_warn "default target bukan graphical.target"; fi
  v_file /usr/share/sddm/themes/mangalofi/Main.qml "tema SDDM mangalofi terpasang"
  v_file /etc/sddm.conf.d/10-umbriel.conf "konfigurasi SDDM terpasang"

  log_step "Verifikasi — konfigurasi"
  for f in "$cfg/umbriel/config.toml" "$cfg/umbriel/keybinds.toml" "$cfg/umbriel/rules.toml" \
           "$cfg/noctalia/config.toml" "$cfg/luciole/config.toml" "$cfg/starship.toml"; do
    v_toml "$f"
  done
  v_file "$cfg/kitty/kitty.conf" "kitty.conf"
  v_file "$cfg/fish/config.fish" "config.fish"
  v_file "$cfg/environment.d/50-umbriel-wayland.conf" "environment.d (Wayland)"
  v_file "$cfg/noctalia/palettes/MangaLofi.json" "palet Noctalia MangaLofi"
  if have python3 && python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$cfg/noctalia/palettes/MangaLofi.json" 2>/dev/null; then
    _v_pass "JSON palet valid"
  else _v_fail "JSON palet rusak/hilang"; fi

  if have umbriel; then
    if umbriel config validate >/dev/null 2>&1 || umbriel validate >/dev/null 2>&1; then
      _v_pass "umbriel config validate: OK"
    else
      _v_fail "umbriel config validate gagal — jalankan manual untuk melihat pesan"
    fi
  fi

  log_step "Verifikasi — portal (file picker & screen share)"
  v_file /usr/share/xdg-desktop-portal/portals/luciole.portal "portal FileChooser Luciole" warn
  if compgen -G "/usr/share/xdg-desktop-portal/portals/*umbriel*.portal" >/dev/null; then
    _v_pass "xdg-desktop-portal-umbriel terpasang (screen share)"
  else _v_warn "xdg-desktop-portal-umbriel belum terpasang — screen share/screenshot portal tidak jalan"; fi
  if [[ -f "$cfg/xdg-desktop-portal/umbriel-portals.conf" ]] && compgen -G "/usr/share/xdg-desktop-portal/*umbriel*portals.conf" >/dev/null; then
    _v_warn "config portal fallback masih ada padahal paket menyediakan sendiri — hapus ~/.config/xdg-desktop-portal/umbriel-portals.conf"
  fi

  log_step "Verifikasi — font & shell"
  if font_installed "JetBrains Mono"; then _v_pass "font JetBrains Mono"; else _v_warn "font JetBrains Mono tidak ditemukan"; fi
  if font_installed "Plus Jakarta Sans"; then _v_pass "font Plus Jakarta Sans"; else _v_warn "font Plus Jakarta Sans tidak ditemukan"; fi
  if [[ "$(getent passwd "${USER:-$(id -un)}" | cut -d: -f7)" == */fish ]]; then _v_pass "login shell = fish"
  else _v_warn "login shell belum fish"; fi

  log_step "Verifikasi — layanan sistem"
  for svc in NetworkManager bluetooth power-profiles-daemon; do
    if systemctl is-enabled "$svc.service" >/dev/null 2>&1; then _v_pass "$svc aktif"
    else _v_warn "$svc belum di-enable"; fi
  done

  log_step "Verifikasi — GPU"
  [[ -n "${GPU_DRIVER:-}" ]] || { detect_system; resolve_gpu; }
  case "$GPU_DRIVER" in
    nvidia)
      if have nvidia-smi && nvidia-smi -L >/dev/null 2>&1; then _v_pass "nvidia-smi: $(nvidia-smi -L | head -n1)"
      else _v_fail "nvidia-smi gagal — modul belum dimuat (belum reboot?) atau build akmod gagal"; fi
      if [[ "$(cat /sys/module/nvidia_drm/parameters/modeset 2>/dev/null)" == Y ]]; then _v_pass "nvidia-drm modeset aktif"
      else _v_warn "nvidia-drm modeset tidak aktif (cek: grep nvidia-drm /proc/cmdline)"; fi
      if [[ -d /sys/module/nouveau ]]; then _v_warn "nouveau masih termuat — seharusnya di-blacklist"; fi
      if secure_boot_enabled; then _v_warn "Secure Boot aktif — pastikan modul NVIDIA bertanda tangan (modinfo -F sig_id nvidia)"; fi ;;
    amd|intel)
      if compgen -G "/sys/class/drm/card*/device/driver" >/dev/null; then _v_pass "driver kernel DRM ($GPU_DRIVER) terpasang"; fi ;;
    *) _v_warn "GPU tidak dikenali" ;;
  esac
  if grep -q '^xwayland *= *true' "$cfg/umbriel/config.toml" 2>/dev/null; then
    if have xwayland-satellite; then _v_pass "XWayland: xwayland-satellite tersedia (app X11/xcb jalan)"
    else _v_warn "xwayland = true tetapi xwayland-satellite tidak terpasang"; fi
  fi
  if pkg_installed steam; then
    _v_pass "Steam terpasang"
    if grep -q '^xwayland *= *true' "$cfg/umbriel/config.toml" 2>/dev/null; then _v_pass "XWayland aktif (dibutuhkan Steam)"
    else _v_fail "Steam terpasang tapi general.xwayland bukan true di config Umbriel"; fi
  fi

  printf '\n%s  %d lulus · %d peringatan · %d gagal%s\n' "$C_BOLD" "$V_PASS" "$V_WARN" "$V_FAIL" "$C_RESET"
  (( V_FAIL == 0 ))
}

if [[ "${STANDALONE_VERIFY:-0}" == 1 ]]; then
  init_logging "verify"
  verify_all
fi
