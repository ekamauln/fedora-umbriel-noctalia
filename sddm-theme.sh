#!/usr/bin/env bash
# =============================================================================
# sddm-theme.sh — pasang tema SDDM dari qylock (github.com/Darkkal44/qylock) dengan aman
#
#   ./sddm-theme.sh list                          daftar tema qylock
#   ./sddm-theme.sh install R1999_1 [opsi]        pasang & aktifkan satu tema
#   ./sddm-theme.sh test R1999_1                  coba di jendela biasa (di sesi Umbriel)
#   ./sddm-theme.sh codecs                        pasang kodek H.264 (RPM Fusion) untuk tema berlatar video
#   ./sddm-theme.sh reset                         kembali ke tema bawaan (MangaLofi)
#   ./sddm-theme.sh remove R1999_1                hapus tema terpasang
#
# Opsi install:  --cursor-patch  tambahkan pointer buatan (bila pointer tak terlihat di greeter Weston)
#                --no-deps       lewati dnf install dependensi
#                --no-activate   pasang saja, jangan jadikan tema aktif
# Tema disalin ke /usr/share/sddm/themes/qylock-<nama>; aktivasi lewat /etc/sddm.conf.d/30-theme.conf.
# TIDAK menjalankan sddm.sh milik qylock (ditulis untuk Arch; mengedit /etc/sddm.conf).
# =============================================================================
set -Eeuo pipefail
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; export PROJECT_ROOT
# shellcheck source=scripts/common.sh
source "$PROJECT_ROOT/scripts/common.sh"
# shellcheck source=scripts/detect.sh
source "$PROJECT_ROOT/scripts/detect.sh"
# shellcheck source=scripts/packages.sh
source "$PROJECT_ROOT/scripts/packages.sh"
# shellcheck source=scripts/backup.sh
source "$PROJECT_ROOT/scripts/backup.sh"

REPO_URL="https://github.com/Darkkal44/qylock.git"
CACHE="$DATA_DIR/qylock"
THEMES_DST="${SDDM_THEMES_DIR:-/usr/share/sddm/themes}"
CONF_DIR="${SDDM_CONF_DIR:-/etc/sddm.conf.d}"
CONF="$CONF_DIR/30-theme.conf"

init_logging "sddm-theme $*"
detect_system

fetch_repo() {
  have git || die "git belum terpasang: sudo dnf install git"
  if [[ -d "$CACHE/.git" ]]; then
    git -C "$CACHE" pull -q --ff-only >>"$LOG_FILE" 2>&1 || log_warn "git pull gagal — memakai cache lama."
  else
    log_info "Mengambil daftar tema qylock (hanya metadata, tanpa 588 MB)…"
    mkdir -p "$(dirname "$CACHE")"
    git clone -q --depth 1 --filter=blob:none --sparse "$REPO_URL" "$CACHE" >>"$LOG_FILE" 2>&1 \
      || die "Gagal mengambil $REPO_URL (cek koneksi)."
  fi
}

theme_names() { git -C "$CACHE" ls-tree --name-only HEAD themes/ | sed 's|^themes/||'; }

theme_id() { local n="${1,,}"; echo "qylock-${n//[^a-z0-9_-]/-}"; }

sddm_components_present() {
  [[ -n "$(find /usr/lib64 /usr/lib /usr/share -type d -name 'SddmComponents*' 2>/dev/null | head -n1)" ]]
}

# Hapus import SddmComponents bila modulnya tidak ada DAN hanya TextConstants (tak terpakai) yang memakainya
patch_sddm_components() { # <direktori-tema>
  local f="$1/Main.qml"
  [[ -f "$f" ]] && grep -q 'import SddmComponents' "$f" || return 0
  sddm_components_present && return 0
  if [[ "$(grep -c 'textConstants' "$f")" -le 1 ]] && ! grep -qE '(PictureBox|PasswordBox|LayoutBox|ComboBox|Clock)\s*\{' "$f"; then
    sed -i -e '/^import SddmComponents/d' -e '/TextConstants *{ *id: *textConstants *}/d' "$f"
    log_ok "SddmComponents tidak ada di sistem → import & TextConstants (tak terpakai) dibuang dari Main.qml"
  else
    log_warn "Tema memakai komponen SddmComponents, tetapi modulnya tidak ditemukan — tema mungkin gagal dimuat."
  fi
}

patch_cursor() { # <direktori-tema>
  local f="$1/Main.qml"
  [[ -f "$f" ]] || return 0
  python3 - "$f" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
MARK = "fedora-umbriel-noctalia: software cursor"
if MARK in s:
    sys.exit(0)
body = s.rstrip()
if not body.endswith("}"):
    print("Main.qml tidak berakhir dengan '}' — patch cursor dilewati", file=sys.stderr); sys.exit(3)
snippet = '''
    // %s (greeter Weston tidak menggambar cursor sistem)
    HoverHandler { id: fuHover }
    Canvas {
        id: fuCursor
        width: 24; height: 24
        x: fuHover.point.position.x - 2
        y: fuHover.point.position.y - 2
        visible: fuHover.hovered
        z: 100000
        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.beginPath()
            ctx.moveTo(2, 2); ctx.lineTo(2, 18); ctx.lineTo(6.5, 14)
            ctx.lineTo(10, 21); ctx.lineTo(13, 19.8); ctx.lineTo(9.6, 13)
            ctx.lineTo(15.5, 13); ctx.closePath()
            ctx.fillStyle = "#fdfaf2"; ctx.fill()
            ctx.lineWidth = 1.5; ctx.strokeStyle = "#121118"; ctx.lineJoin = "round"; ctx.stroke()
        }
    }
''' % MARK
i = body.rfind("}")
open(p, "w", encoding="utf-8").write(body[:i] + snippet + body[i:] + "\n")
PY
  log_ok "pointer buatan ditambahkan ke Main.qml (hapus dengan memasang ulang tanpa --cursor-patch)"
}

has_video() { find "$1" -maxdepth 2 \( -name '*.mp4' -o -name '*.webm' -o -name '*.mkv' \) | grep -q .; }

codecs_ok() { pkg_installed ffmpeg || pkg_installed libavcodec-freeworld; }

cmd_list() {
  fetch_repo
  log_step "Tema qylock"
  theme_names | paste -sd" " | fold -s -w 96 | sed "s/^/   /"
  log_info "Pasang: ./sddm-theme.sh install <nama>   (huruf besar/kecil sesuai nama folder)"
}

cmd_install() {
  local name="${1:-}"; shift || true
  local cursor_patch=0 deps=1 activate=1
  while (( $# )); do
    case "$1" in
      --cursor-patch) cursor_patch=1 ;;
      --no-deps) deps=0 ;;
      --no-activate) activate=0 ;;
      *) die "Opsi tidak dikenal: $1" ;;
    esac; shift
  done
  [[ -n "$name" ]] || die "Pemakaian: ./sddm-theme.sh install <nama>   (lihat: ./sddm-theme.sh list)"
  fetch_repo
  theme_names | grep -qx "$name" || die "Tema '$name' tidak ada di qylock. Lihat: ./sddm-theme.sh list"

  have python3 || die "python3 diperlukan."
  if (( deps )); then
    require_sudo
    pkg_install_section "$PACKAGES_DIR/fedora-45.txt" sddm-themes
  else
    require_sudo
  fi

  log_info "Mengunduh tema $name…"
  git -C "$CACHE" sparse-checkout add "themes/$name" >>"$LOG_FILE" 2>&1 || die "Gagal mengambil themes/$name."
  local src="$CACHE/themes/$name"
  [[ -f "$src/Main.qml" ]] || die "Tema '$name' tidak punya Main.qml."

  local id dst work
  id="$(theme_id "$name")"; dst="$THEMES_DST/$id"
  work="$(mktemp -d)"; cp -a "$src/." "$work/"
  rm -f "$work/preview.jpg.bak"

  patch_sddm_components "$work"
  (( cursor_patch )) && patch_cursor "$work"

  log_info "Memasang ke $dst"
  deploy_tree_raw "$work" "$dst" 644 root
  rm -rf "$work"
  if have restorecon; then run sudo restorecon -RF "$dst" || true; fi

  if has_video "$src" && ! codecs_ok; then
    log_warn "Tema ini berlatar video H.264. Fedora (ffmpeg-free) tidak membawa H.264 → latar kemungkinan hitam/tidak diputar."
    log_warn "Pasang kodek:  ./sddm-theme.sh codecs   (RPM Fusion; mengganti ffmpeg-free → ffmpeg)"
  fi

  if (( activate )); then
    local tmp; tmp="$(mktemp)"
    printf '# Dibuat oleh sddm-theme.sh — hapus file ini untuk kembali ke tema bawaan (MangaLofi)\n[Theme]\nCurrent=%s\n' "$id" >"$tmp"
    _deploy "$tmp" "$CONF" 644 root no
    rm -f "$tmp"
    log_ok "Tema aktif: $id (berlaku di layar login berikutnya)"
    if [[ -f /etc/sddm.conf ]] && grep -q '^Current=' /etc/sddm.conf 2>/dev/null; then
      log_warn "/etc/sddm.conf berisi Current= dan menimpa conf.d — hapus baris itu agar tema ini berlaku."
    fi
  fi
  log_info "Uji dulu tanpa reboot (di terminal sesi Umbriel):  ./sddm-theme.sh test $name"
  log_info "Kalau layar login bermasalah:  ./sddm-theme.sh reset"
}

cmd_test() {
  local name="${1:-}" id dir
  [[ -n "$name" ]] || die "Pemakaian: ./sddm-theme.sh test <nama>"
  id="$(theme_id "$name")"; dir="$THEMES_DST/$id"
  [[ -f "$dir/Main.qml" ]] || die "Tema belum terpasang: $dir"
  have sddm-greeter-qt6 || die "sddm-greeter-qt6 tidak ditemukan (paket sddm terpasang?)"
  [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]] || die "Jalankan dari dalam sesi grafis (terminal kitty di Umbriel)."
  log_info "Membuka greeter uji. Tutup jendelanya (atau Ctrl+C) untuk selesai. Perhatikan pesan error di bawah:"
  sddm-greeter-qt6 --test-mode --theme "$dir" 2>&1 | tee -a "$LOG_FILE" || true
}

cmd_codecs() {
  # shellcheck source=modules/10-gpu.sh
  source "$PROJECT_ROOT/modules/10-gpu.sh"
  require_sudo
  _ensure_rpmfusion
  log_warn "Ini mengganti ffmpeg-free dengan ffmpeg penuh (RPM Fusion) untuk SELURUH sistem. Periksa daftar transaksi dnf."
  confirm "Lanjut mengganti ffmpeg-free → ffmpeg?" || die "Dibatalkan."
  run_visible sudo dnf swap -y ffmpeg-free ffmpeg --allowerasing
  log_ok "Kodek terpasang. Uji lagi: ./sddm-theme.sh test <nama>"
}

cmd_reset() {
  require_sudo
  sudo rm -f "$CONF"
  log_ok "Tema kembali ke bawaan (MangaLofi dari 10-umbriel.conf)."
}

cmd_remove() {
  local name="${1:-}" id
  [[ -n "$name" ]] || die "Pemakaian: ./sddm-theme.sh remove <nama>"
  id="$(theme_id "$name")"
  [[ "$id" == qylock-* ]] || die "Nama tidak valid."
  require_sudo
  sudo rm -rf "${THEMES_DST:?}/$id"
  log_ok "Dihapus: $THEMES_DST/$id  (jalankan 'reset' bila tema ini masih aktif)"
}

case "${1:-help}" in
  list)    cmd_list ;;
  install) shift; cmd_install "$@" ;;
  test)    shift; cmd_test "${1:-}" ;;
  codecs)  cmd_codecs ;;
  reset)   cmd_reset ;;
  remove)  shift; cmd_remove "${1:-}" ;;
  -h|--help|help) sed -n '2,19p' "${BASH_SOURCE[0]}" ;;
  *) die "Perintah tidak dikenal: $1  (lihat ./sddm-theme.sh --help)" ;;
esac
