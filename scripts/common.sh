#!/usr/bin/env bash
# =============================================================================
# scripts/common.sh — helper bersama (di-source, jangan dieksekusi langsung)
# =============================================================================

[[ -n "${_FUN_COMMON_LOADED:-}" ]] && return 0
_FUN_COMMON_LOADED=1

USER="${USER:-$(id -un)}"
export USER

PROJECT_ROOT="${PROJECT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export PROJECT_ROOT
CONFIGS_DIR="$PROJECT_ROOT/configs"
PACKAGES_DIR="$PROJECT_ROOT/packages"
SCRIPTS_DIR="$PROJECT_ROOT/scripts"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
STATE_DIR="$STATE_HOME/fedora-umbriel"
DATA_DIR="$DATA_HOME/fedora-umbriel"
LOG_FILE="${LOG_FILE:-$STATE_DIR/install.log}"
BACKUP_ROOT="$DATA_DIR/backups"
MANIFEST="$DATA_DIR/manifest.tsv"
BACKUP_DIR="${BACKUP_DIR:-}"

# Flag global (diset oleh install.sh)
DRY_RUN="${DRY_RUN:-0}"
ASSUME_YES="${ASSUME_YES:-0}"
WITH_OPTIONAL="${WITH_OPTIONAL:-0}"
NO_UPGRADE="${NO_UPGRADE:-0}"
GPU_CHOICE="${GPU_CHOICE:-auto}"      # auto|amd|intel|nvidia
GPU_DRIVER=""                          # hasil resolve_gpu
WITH_STEAM="${WITH_STEAM:-0}"
ALLOW_SECUREBOOT="${ALLOW_SECUREBOOT:-0}"
UMBRIEL_XWAYLAND="${UMBRIEL_XWAYLAND:-true}"   # default aktif: banyak app (AppImage Qt/xcb, Steam) butuh X11
CURSOR_THEME="${CURSOR_THEME:-Adwaita}"
CURSOR_SIZE="${CURSOR_SIZE:-24}"

# Aset tema
WALLPAPER_NAME="mangalofi-night.png"
WALLPAPER_PATH=""

# ── Warna ────────────────────────────────────────────────────────────────────
if [[ -t 1 ]]; then
  C_RESET=$'\e[0m'; C_BOLD=$'\e[1m'; C_DIM=$'\e[2m'
  C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'
  C_BLUE=$'\e[34m'; C_AMBER=$'\e[38;5;172m'
else
  C_RESET=''; C_BOLD=''; C_DIM=''; C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''; C_AMBER=''
fi

# ── Logging ──────────────────────────────────────────────────────────────────
init_logging() {
  mkdir -p "$STATE_DIR" "$DATA_DIR"
  : >>"$LOG_FILE"
  printf '\n===== %s | %s =====\n' "$(date '+%F %T')" "${*:-session}" >>"$LOG_FILE"
}
_log_file() { printf '%s\n' "$*" >>"$LOG_FILE" 2>/dev/null || true; }
log_info() { printf '%s  %s\n' "${C_BLUE}•${C_RESET}" "$*";                 _log_file "[info] $*"; }
log_ok()   { printf '%s  %s\n' "${C_GREEN}✔${C_RESET}" "$*";                _log_file "[ ok ] $*"; }
log_skip() { printf '%s  %s\n' "${C_DIM}–${C_RESET}" "$*";                  _log_file "[skip] $*"; }
log_warn() { printf '%s  %s\n' "${C_YELLOW}!${C_RESET}" "$*" >&2;           _log_file "[warn] $*"; }
log_err()  { printf '%s  %s\n' "${C_RED}✘${C_RESET}" "$*" >&2;              _log_file "[err ] $*"; }
log_step() { printf '\n%s▸ %s%s\n' "${C_BOLD}${C_AMBER}" "$*" "$C_RESET";   _log_file "[step] $*"; }
die()      { log_err "$*"; exit 1; }

# ── Eksekusi perintah ────────────────────────────────────────────────────────
# run          : output ke log saja (tenang)
# run_visible  : output tampil di layar + log (untuk dnf/curl yang lama)
run() {
  _log_file "[cmd] $*"
  if (( DRY_RUN )); then
    printf '%s  %s\n' "${C_DIM}dry-run${C_RESET}" "$*"
    return 0
  fi
  "$@" >>"$LOG_FILE" 2>&1
}

run_visible() {
  local rc=0
  _log_file "[cmd] $*"
  if (( DRY_RUN )); then
    printf '%s  %s\n' "${C_DIM}dry-run${C_RESET}" "$*"
    return 0
  fi
  "$@" 2>&1 | tee -a "$LOG_FILE" || rc="${PIPESTATUS[0]}"
  return "$rc"
}

confirm() {
  local prompt="${1:-Lanjut?}" reply
  (( ASSUME_YES )) && return 0
  read -r -p "${C_AMBER}?${C_RESET}  $prompt [y/N] " reply || return 1
  [[ "$reply" =~ ^[YyJj]$ ]]
}

# ── sudo ─────────────────────────────────────────────────────────────────────
_SUDO_KEEPALIVE_PID=""
require_sudo() {
  (( DRY_RUN )) && return 0
  command -v sudo >/dev/null 2>&1 || die "sudo tidak ditemukan. Install dulu sebagai root: dnf install sudo, lalu tambahkan user ke grup wheel."
  log_info "Meminta akses sudo…"
  sudo -v || die "Gagal mendapatkan akses sudo."
  ( while true; do sleep 45; sudo -n true 2>/dev/null || exit 0; kill -0 "$$" 2>/dev/null || exit 0; done ) &
  _SUDO_KEEPALIVE_PID=$!
}
stop_sudo_keepalive() {
  if [[ -n "$_SUDO_KEEPALIVE_PID" ]]; then kill "$_SUDO_KEEPALIVE_PID" 2>/dev/null || true; fi
}

# ── Template sederhana: @TOKEN@ ──────────────────────────────────────────────
render_template() {
  sed -e "s|@HOME@|${HOME}|g" \
      -e "s|@USER@|${USER}|g" \
      -e "s|@XWAYLAND@|${UMBRIEL_XWAYLAND}|g" \
      -e "s|@CURSOR_THEME@|${CURSOR_THEME}|g" \
      -e "s|@CURSOR_SIZE@|${CURSOR_SIZE}|g" \
      -e "s|@CONFIG_HOME@|${CONFIG_HOME}|g" \
      -e "s|@DATA_DIR@|${DATA_DIR}|g" \
      "$1"
}

# ── Utilitas kecil ───────────────────────────────────────────────────────────
have() { command -v "$1" >/dev/null 2>&1; }

# Font terpasang? (tanpa `fc-list | grep -q`: grep -q menutup pipa lebih dulu, fc-list
# kena SIGPIPE, dan di bawah `set -o pipefail` hasilnya salah → selalu "tidak ada")
font_installed() {
  local out; out="$(fc-list 2>/dev/null || true)"
  [[ "${out,,}" == *"${1,,}"* ]]
}

# Pastikan wallpaper bawaan tema ada (dibuat sekali dengan python3, tanpa dependensi)
ensure_wallpaper() {
  local out="$DATA_DIR/wallpaper/$WALLPAPER_NAME"
  WALLPAPER_PATH="$out"
  if (( DRY_RUN )); then log_info "dry-run: wallpaper akan dibuat di $out"; return 0; fi
  if [[ -s "$out" ]]; then return 0; fi
  have python3 || die "python3 diperlukan untuk membuat wallpaper (jalankan modul 01 dulu)."
  mkdir -p "$(dirname "$out")"
  log_info "Membuat wallpaper MangaLofi (beberapa detik)…"
  python3 "$CONFIGS_DIR/noctalia/gen-wallpaper.py" "$out" >>"$LOG_FILE" 2>&1 \
    || die "Gagal membuat wallpaper (lihat $LOG_FILE)."
}

# Unduh font fallback bila paket dnf tidak ada: download_font <url> <tujuan>
download_font() {
  local url="$1" dest="$2" tmp
  [[ -s "$dest" ]] && return 0
  if (( DRY_RUN )); then log_info "dry-run: unduh $url"; return 0; fi
  tmp="$(mktemp)"
  if curl -fsSL --retry 3 --max-time 120 -o "$tmp" "$url"; then
    sudo install -D -m 644 "$tmp" "$dest"
    rm -f "$tmp"
    return 0
  fi
  rm -f "$tmp"
  return 1
}

# Cursor bertema amber (Bibata Modern Amber) di ~/.local/share/icons.
# Mengatur CURSOR_THEME; jatuh ke Adwaita bila unduhan gagal. Idempoten.
CURSOR_THEME_NAME="Bibata-Modern-Amber"
CURSOR_THEME_URL="https://github.com/ful1e5/Bibata_Cursor/releases/download/v2.0.7/Bibata-Modern-Amber.tar.xz"
ensure_cursor_theme() {
  local icons="$DATA_HOME/icons" tmp
  if [[ -d "$icons/$CURSOR_THEME_NAME/cursors" || -d "/usr/share/icons/$CURSOR_THEME_NAME/cursors" ]]; then
    CURSOR_THEME="$CURSOR_THEME_NAME"; return 0
  fi
  if (( DRY_RUN )); then
    log_info "dry-run: unduh cursor $CURSOR_THEME_NAME → $icons"; CURSOR_THEME="$CURSOR_THEME_NAME"; return 0
  fi
  have tar || die "tar tidak ada."
  log_info "Mengunduh cursor $CURSOR_THEME_NAME…"
  tmp="$(mktemp)"
  if curl -fsSL --retry 3 --max-time 120 -o "$tmp" "$CURSOR_THEME_URL" \
     && mkdir -p "$icons" && tar -xJf "$tmp" -C "$icons" && [[ -d "$icons/$CURSOR_THEME_NAME/cursors" ]]; then
    CURSOR_THEME="$CURSOR_THEME_NAME"
    log_ok "cursor $CURSOR_THEME_NAME terpasang di ${icons/#$HOME/~}"
  else
    CURSOR_THEME="Adwaita"
    log_warn "Gagal memasang cursor $CURSOR_THEME_NAME — memakai Adwaita (hitam)."
  fi
  rm -f "$tmp"
}
