#!/usr/bin/env bash
# modules/02-repositories.sh — repo Terra (Umbriel, Luciole) dan Brave
MODULE_DESC="Repositori (Terra, Brave)"

TERRA_REPO_URL='https://repos.fyralabs.com/terra$releasever'
BRAVE_REPO_FILE_URL="https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo"
BRAVE_KEY_URL="https://brave-browser-rpm-release.s3.brave.com/brave-core.asc"

_add_terra() {
  if [[ -f /etc/yum.repos.d/terra.repo ]] || pkg_installed terra-release; then
    log_skip "repo Terra sudah ada"; return 0
  fi
  local rel="${OS_VERSION_ID:-45}"
  if ! curl -fsSL --max-time 20 -o /dev/null "https://repos.fyralabs.com/terra${rel}/repodata/repomd.xml" 2>/dev/null; then
    log_warn "Tidak bisa memverifikasi https://repos.fyralabs.com/terra${rel} — lanjut, dnf akan memberi tahu bila repo untuk Fedora ${rel} belum ada."
  fi
  log_info "Menambahkan repo Terra (Umbriel & Luciole ada di sini)"
  # Sesuai instruksi resmi Terra: bootstrap terra-release lewat --repofrompath.
  # --nogpgcheck hanya untuk paket terra-release itu sendiri; repo yang terpasang memakai gpgkey-nya.
  run_visible sudo dnf install -y --nogpgcheck --repofrompath "terra,${TERRA_REPO_URL}" terra-release \
    || die "Gagal menambahkan repo Terra. Cek apakah Terra sudah mendukung Fedora ${rel}: https://terra.fyralabs.com"
}

_add_brave() {
  if [[ -f /etc/yum.repos.d/brave-browser.repo ]]; then log_skip "repo Brave sudah ada"; return 0; fi
  log_info "Menambahkan repo Brave"
  if (( DRY_RUN )); then log_info "dry-run: unduh $BRAVE_REPO_FILE_URL → /etc/yum.repos.d/brave-browser.repo"; return 0; fi
  local tmp; tmp="$(mktemp)"
  curl -fsSL --retry 3 -o "$tmp" "$BRAVE_REPO_FILE_URL" || { rm -f "$tmp"; die "Gagal mengunduh repo Brave."; }
  sudo install -D -m 644 "$tmp" /etc/yum.repos.d/brave-browser.repo
  rm -f "$tmp"
  run sudo rpm --import "$BRAVE_KEY_URL" || log_warn "Impor kunci GPG Brave gagal (dnf akan mencoba lagi dari repo file)."
  _manifest_add root /etc/yum.repos.d/brave-browser.repo "-"
}

module_run() {
  _add_terra
  _add_brave
  log_info "Menyegarkan cache repo"
  run_visible sudo dnf makecache --refresh
  log_ok "repositori siap"
}
