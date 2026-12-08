#!/usr/bin/env bash
# =============================================================================
# scripts/packages.sh — pemasangan paket dari packages/*.txt
#
# Format berkas:
#   [nama-seksi]
#   paket-biasa        # opsional: hanya peringatan bila tidak ada
#   !paket-wajib       # wajib: instalasi dihentikan bila gagal terpasang
# =============================================================================
[[ -n "${_FUN_PACKAGES_LOADED:-}" ]] && return 0
_FUN_PACKAGES_LOADED=1

# Terpasang bila ada paket bernama itu ATAU paket lain yang menyediakannya
# (mis. util-linux-user sudah digabung ke util-linux di Fedora 45).
pkg_installed() { rpm -q --quiet "$1" 2>/dev/null || rpm -q --quiet --whatprovides "$1" 2>/dev/null; }

_pkg_section_entries() {
  awk -v sec="$2" '
    /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
    /^\[.*\][[:space:]]*$/ { gsub(/^\[|\][[:space:]]*$/, ""); cur = $0; next }
    cur == sec {
      sub(/[[:space:]]+#.*$/, "")
      n = split($0, parts, /[[:space:]]+/)
      for (i = 1; i <= n; i++) if (parts[i] != "") print parts[i]
    }' "$1"
}

# pkg_install_section <berkas> <seksi>
pkg_install_section() {
  local file="$1" section="$2" entry name
  local -a want=() required=() missing=()

  [[ -f "$file" ]] || die "Berkas paket tidak ada: $file"
  while IFS= read -r entry; do
    [[ -n "$entry" ]] || continue
    if [[ "$entry" == '!'* ]]; then name="${entry#!}"; required+=("$name"); else name="$entry"; fi
    want+=("$name")
  done < <(_pkg_section_entries "$file" "$section")

  if (( ${#want[@]} == 0 )); then log_skip "seksi [$section] kosong"; return 0; fi

  if (( DRY_RUN )); then
    log_info "dry-run: dnf install [$section]: ${want[*]}"
    return 0
  fi

  for name in "${want[@]}"; do pkg_installed "$name" || missing+=("$name"); done
  if (( ${#missing[@]} )); then
    log_info "Memasang [$section]: ${missing[*]}"
    run_visible sudo dnf install -y --skip-unavailable "${missing[@]}" || true
  else
    log_skip "[$section] sudah lengkap"
  fi

  for name in "${required[@]}"; do
    pkg_installed "$name" || die "Paket wajib '$name' gagal terpasang (seksi [$section]). Lihat $LOG_FILE"
  done
  for name in "${want[@]}"; do
    [[ " ${required[*]} " == *" $name "* ]] && continue
    pkg_installed "$name" || log_warn "paket opsional tidak terpasang / tidak tersedia: $name"
  done
}

# pkg_first_available nama1 nama2 … → cetak nama pertama yang ada di repo (atau sudah terpasang)
pkg_first_available() {
  local n
  for n in "$@"; do
    if pkg_installed "$n"; then echo "$n"; return 0; fi
    if [[ -n "$(dnf repoquery --quiet --available "$n" 2>/dev/null || true)" ]]; then echo "$n"; return 0; fi
  done
  return 1
}

# pkg_install_one_of nama1 nama2 … → pasang kandidat pertama yang tersedia
pkg_install_one_of() {
  local pick
  if (( DRY_RUN )); then log_info "dry-run: pasang salah satu dari: $*"; return 0; fi
  if pick="$(pkg_first_available "$@")"; then
    if pkg_installed "$pick"; then log_skip "$pick sudah terpasang"; return 0; fi
    run_visible sudo dnf install -y "$pick"
    return 0
  fi
  return 1
}

# Paket inti yang dilacak update.sh / uninstall.sh
STACK_PACKAGES=(umbriel-nightly luciole-nightly noctalia sddm sddm-wayland-generic kitty fish starship brave-browser)
