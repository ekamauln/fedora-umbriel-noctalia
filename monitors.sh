#!/usr/bin/env bash
# =============================================================================
# monitors.sh — atur layout monitor untuk Umbriel (sesi) dan SDDM (layar login)
#
#   ./monitors.sh list                       tampilkan monitor, mode, posisi, urutan kiri→kanan
#   ./monitors.sh arrange A B [C…]           urutan KIRI→KANAN (nama connector), tulis & terapkan
#   ./monitors.sh swap                       balik urutan kiri↔kanan saat ini
#   ./monitors.sh save                       simpan layout yang SEKARANG tampil (mis. hasil wdisplays)
#   ./monitors.sh greeter NAMA               layar login SDDM hanya di monitor NAMA
#   ./monitors.sh greeter-reset              kembalikan layar login ke bawaan
#
# list/arrange/swap/save harus dijalankan DI DALAM sesi Umbriel (terminal kitty).
# Umbriel: ditulis ke ~/.config/umbriel/outputs.toml (di-include config.toml; reload otomatis).
# SDDM   : /etc/sddm/weston.ini + /etc/sddm.conf.d/20-greeter-monitor.conf
# =============================================================================
set -Eeuo pipefail
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; export PROJECT_ROOT
# shellcheck source=scripts/common.sh
source "$PROJECT_ROOT/scripts/common.sh"
# shellcheck source=scripts/backup.sh
source "$PROJECT_ROOT/scripts/backup.sh"

OUT_FILE="$CONFIG_HOME/umbriel/outputs.toml"
DRM_SYSFS="${DRM_SYSFS:-/sys/class/drm}"
GREETER_INI=/etc/sddm/weston.ini
GREETER_CONF=/etc/sddm.conf.d/20-greeter-monitor.conf

init_logging "monitors $*"

need_session() {
  [[ -n "${WAYLAND_DISPLAY:-}" ]] || die "Jalankan dari dalam sesi Umbriel (terminal kitty), bukan dari TTY/SSH."
  have wlr-randr || die "wlr-randr belum terpasang:  sudo dnf install wlr-randr"
  have jq        || die "jq belum terpasang:  sudo dnf install jq"
}

# name<TAB>lebar<TAB>tinggi<TAB>scale<TAB>transform<TAB>x<TAB>y  (hanya monitor aktif)
live_enabled() {
  wlr-randr --json | jq -r '.[] | select(.enabled == true)
    | (first(.modes[] | select(.current == true))) as $m
    | [.name, $m.width, $m.height, (.scale // 1), (.transform // "normal"), (.position.x // 0), (.position.y // 0)]
    | @tsv'
}
live_disabled() { wlr-randr --json | jq -r '.[] | select(.enabled == false) | .name'; }

# Urutan kiri→kanan berdasarkan posisi x sekarang
live_order() { live_enabled | sort -t$'\t' -k6,6n | cut -f1; }

fmt_scale() { awk -v s="$1" 'BEGIN { printf "%.2f", s }'; }

# lebar logis = lebar mode / scale (tertukar dengan tinggi bila diputar 90/270)
logical_width() { # w h scale transform
  awk -v w="$1" -v h="$2" -v s="$3" -v t="$4" 'BEGIN {
    if (t ~ /90|270/) w = h
    printf "%d", w / s }'
}

cmd_list() {
  need_session
  log_step "Monitor aktif (kiri → kanan)"
  local name w h s t x y
  while IFS=$'\t' read -r name w h s t x y; do
    printf '   %-12s %sx%s  scale %s  posisi [%s, %s]  %s\n' "$name" "$w" "$h" "$s" "$x" "$y" "$t"
  done < <(live_enabled | sort -t$'\t' -k6,6n)
  local d; d="$(live_disabled | tr '\n' ' ')"
  [[ -z "$d" ]] || log_info "Nonaktif: $d"
  log_info "Urutan kiri→kanan: $(live_order | tr '\n' ' ')"
  log_info "Konfigurasi tersimpan: ${OUT_FILE/#$HOME/~} $( [[ -f "$OUT_FILE" ]] && echo '(ada)' || echo '(belum ada → posisi otomatis)' )"
}

# Tulis file output & validasi; kembalikan file lama bila ditolak.
apply_outputs_file() { # <file-sementara>
  local tmp="$1" bak
  bak="$(backup_path "$OUT_FILE" user)"
  install -D -m 644 "$tmp" "$OUT_FILE"
  _manifest_add user "$OUT_FILE" "$bak"
  if have umbriel && ! { umbriel config validate >/dev/null 2>&1 || umbriel validate >/dev/null 2>&1; }; then
    log_err "umbriel config validate menolak hasilnya — mengembalikan file sebelumnya."
    if [[ "$bak" != "-" ]]; then cp -a "$bak" "$OUT_FILE"; else rm -f "$OUT_FILE"; fi
    die "Tidak ada yang diubah. Cek: umbriel config validate"
  fi
  have umbriel && { umbriel msg config-reload >/dev/null 2>&1 || true; }
  log_ok "layout diterapkan → ${OUT_FILE/#$HOME/~}"
}

cmd_arrange() {
  need_session
  (( $# >= 1 )) || die "Pemakaian: ./monitors.sh arrange <kiri> [tengah…] <kanan>   (nama dari './monitors.sh list')"
  local -a order=("$@") live=() missing=()
  local name
  mapfile -t live < <(live_enabled | cut -f1)
  for name in "${order[@]}"; do
    [[ " ${live[*]} " == *" $name "* ]] || die "Monitor '$name' tidak aktif. Yang ada: ${live[*]}"
  done
  for name in "${live[@]}"; do
    [[ " ${order[*]} " == *" $name "* ]] || missing+=("$name")
  done
  (( ${#missing[@]} == 0 )) || die "Sebutkan SEMUA monitor aktif. Belum disebut: ${missing[*]}"

  declare -A W H S T
  local w h s t x y
  while IFS=$'\t' read -r name w h s t x y; do W[$name]=$w; H[$name]=$h; S[$name]=$s; T[$name]=$t; done < <(live_enabled)

  local tmp; tmp="$(mktemp)"
  {
    echo "# Dibuat oleh monitors.sh — urutan kiri→kanan: ${order[*]}"
    echo "# Edit boleh; jalankan ulang './monitors.sh arrange …' untuk menimpa."
    local cx=0 lw
    for name in "${order[@]}"; do
      lw="$(logical_width "${W[$name]}" "${H[$name]}" "${S[$name]}" "${T[$name]}")"
      printf '\n[output.%s]\nposition = [%d, 0]\nscale = %s\n' "$name" "$cx" "$(fmt_scale "${S[$name]}")"
      cx=$((cx + lw))
    done
  } >"$tmp"
  apply_outputs_file "$tmp"; rm -f "$tmp"
  log_info "Urutan kiri→kanan sekarang: ${order[*]}"
}

cmd_swap() {
  need_session
  local -a cur=() rev=()
  mapfile -t cur < <(live_order)
  (( ${#cur[@]} >= 2 )) || die "Hanya ${#cur[@]} monitor aktif — tidak ada yang ditukar."
  local i; for (( i=${#cur[@]}-1; i>=0; i-- )); do rev+=("${cur[i]}"); done
  log_info "Urutan sekarang: ${cur[*]}  →  baru: ${rev[*]}"
  cmd_arrange "${rev[@]}"
}

cmd_save() {
  need_session
  local tmp name w h s t x y; tmp="$(mktemp)"
  {
    echo "# Disimpan oleh monitors.sh dari layout yang sedang aktif."
    while IFS=$'\t' read -r name w h s t x y; do
      printf '\n[output.%s]\nposition = [%s, %s]\nscale = %s\n' "$name" "$x" "$y" "$(fmt_scale "$s")"
    done < <(live_enabled | sort -t$'\t' -k6,6n)
    while IFS= read -r name; do
      [[ -n "$name" ]] && printf '\n[output.%s]\nenabled = false\n' "$name"
    done < <(live_disabled)
  } >"$tmp"
  apply_outputs_file "$tmp"; rm -f "$tmp"
}

# Connector yang terhubung, dari sysfs (tidak butuh sesi): card1-HDMI-A-1 → HDMI-A-1
connected_connectors() {
  local d
  for d in "$DRM_SYSFS"/card*-*; do
    [[ -r "$d/status" && "$(<"$d/status")" == connected ]] || continue
    d="${d##*/}"; echo "${d#card*-}"
  done
}

cmd_greeter() {
  local keep="${1:-}"; local -a conns=() off=()
  mapfile -t conns < <(connected_connectors)
  [[ -n "$keep" ]] || die "Pemakaian: ./monitors.sh greeter <connector>   (terhubung: ${conns[*]:-tidak terdeteksi})"
  [[ " ${conns[*]} " == *" $keep "* ]] || die "'$keep' tidak terhubung. Yang terhubung: ${conns[*]:-tidak terdeteksi}"
  local c; for c in "${conns[@]}"; do [[ "$c" == "$keep" ]] || off+=("$c"); done
  (( ${#off[@]} )) || { log_info "Hanya satu monitor terhubung — tidak perlu pengaturan greeter."; return 0; }

  require_sudo
  local ini conf; ini="$(mktemp)"; conf="$(mktemp)"
  {
    echo "# Dibuat oleh monitors.sh — layar login hanya di $keep"
    for c in "${off[@]}"; do printf '\n[output]\nname=%s\nmode=off\n' "$c"; done
  } >"$ini"
  printf '# Dibuat oleh monitors.sh\n[Wayland]\nCompositorCommand=/usr/bin/weston --shell=kiosk --config=%s\n' "$GREETER_INI" >"$conf"
  _deploy "$ini"  "$GREETER_INI"  644 root no
  _deploy "$conf" "$GREETER_CONF" 644 root no
  rm -f "$ini" "$conf"
  log_ok "Layar login SDDM → hanya di $keep (dimatikan di greeter: ${off[*]})"
  log_info "Berlaku di boot/login berikutnya. Jika layar login bermasalah: ./monitors.sh greeter-reset"
}

cmd_greeter_reset() {
  require_sudo
  sudo rm -f "$GREETER_INI" "$GREETER_CONF"
  log_ok "Konfigurasi greeter dihapus — SDDM kembali ke bawaan."
}

case "${1:-list}" in
  list)           cmd_list ;;
  arrange)        shift; cmd_arrange "$@" ;;
  swap)           cmd_swap ;;
  save)           cmd_save ;;
  greeter)        shift; cmd_greeter "${1:-}" ;;
  greeter-reset)  cmd_greeter_reset ;;
  -h|--help|help) sed -n '2,15p' "${BASH_SOURCE[0]}" ;;
  *) die "Perintah tidak dikenal: $1  (lihat ./monitors.sh --help)" ;;
esac
