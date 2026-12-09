#!/usr/bin/env bash
# =============================================================================
# scripts/backup.sh — deploy config dengan backup otomatis + manifest
#
# Setiap file yang ditulis installer dicatat di $MANIFEST:
#   <scope>\t<path-tujuan>\t<path-backup atau ->
# Dipakai uninstall.sh untuk mengembalikan kondisi awal.
# Backup hanya dibuat bila file tujuan sudah ada DAN isinya berbeda.
# =============================================================================
[[ -n "${_FUN_BACKUP_LOADED:-}" ]] && return 0
_FUN_BACKUP_LOADED=1

ensure_backup_dir() {
  [[ -n "$BACKUP_DIR" ]] && return 0
  BACKUP_DIR="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"
  (( DRY_RUN )) || mkdir -p "$BACKUP_DIR"
}

# backup_path <dst> <scope>  → cetak path backup, atau "-" bila tidak ada yang dibackup
backup_path() {
  local dst="$1" scope="$2" bak
  ensure_backup_dir
  bak="$BACKUP_DIR/${dst#/}"
  if [[ "$scope" == root ]]; then
    if ! sudo test -e "$dst"; then echo "-"; return 0; fi
    mkdir -p "$(dirname "$bak")"
    sudo cp -a "$dst" "$bak"
    sudo chown -R "$(id -u):$(id -g)" "$bak"
  else
    if [[ ! -e "$dst" && ! -L "$dst" ]]; then echo "-"; return 0; fi
    mkdir -p "$(dirname "$bak")"
    cp -a "$dst" "$bak"
  fi
  echo "$bak"
}

_manifest_has() {
  [[ -f "$MANIFEST" ]] || return 1
  awk -F'\t' -v d="$1" '$2 == d { f = 1 } END { exit !f }' "$MANIFEST"
}

_manifest_add() { # scope dst backup
  mkdir -p "$(dirname "$MANIFEST")"
  # Simpan backup ASLI (kondisi sebelum installer pernah menyentuh file ini).
  _manifest_has "$2" || printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$MANIFEST"
}

# _deploy <src> <dst> <mode> <scope> <render:yes|no>
_deploy() {
  local src="$1" dst="$2" mode="$3" scope="$4" render="$5" tmp bak

  if (( DRY_RUN )); then
    printf '%s  tulis %s%s\n' "${C_DIM}dry-run${C_RESET}" "$dst" "$([[ "$scope" == root ]] && echo ' (root)')"
    return 0
  fi
  [[ -f "$src" ]] || die "Sumber config tidak ada: $src"

  tmp="$(mktemp)"
  if [[ "$render" == yes ]]; then render_template "$src" >"$tmp"; else cp -f "$src" "$tmp"; fi

  if [[ "$scope" == root ]]; then
    if sudo test -f "$dst" && sudo cmp -s "$tmp" "$dst"; then
      rm -f "$tmp"; log_skip "$dst (tidak berubah)"; return 0
    fi
    bak="$(backup_path "$dst" root)"
    sudo install -D -m "$mode" "$tmp" "$dst"
  else
    if [[ -f "$dst" ]] && cmp -s "$tmp" "$dst"; then
      rm -f "$tmp"; log_skip "$dst (tidak berubah)"; return 0
    fi
    bak="$(backup_path "$dst" user)"
    install -D -m "$mode" "$tmp" "$dst"
  fi
  rm -f "$tmp"
  _manifest_add "$scope" "$dst" "$bak"
  if [[ "$bak" != "-" ]]; then
    log_ok "$dst  ${C_DIM}(backup: ${bak/#$HOME/~})${C_RESET}"
  else
    log_ok "$dst"
  fi
}

# deploy_file <src> <dst> [mode=644] [scope=user|root]   — dengan substitusi @TOKEN@
deploy_file() { _deploy "$1" "$2" "${3:-644}" "${4:-user}" yes; }
# deploy_raw  <src> <dst> [mode=644] [scope=user|root]   — salin apa adanya (binary)
deploy_raw()  { _deploy "$1" "$2" "${3:-644}" "${4:-user}" no; }

# deploy_tree <srcdir> <dstdir> [mode=644] [scope=user|root]
deploy_tree() {
  local srcdir="$1" dstdir="$2" mode="${3:-644}" scope="${4:-user}" f rel
  while IFS= read -r -d '' f; do
    rel="${f#"$srcdir"/}"
    deploy_file "$f" "$dstdir/$rel" "$mode" "$scope"
  done < <(find "$srcdir" -type f -print0 | sort -z)
}

# Kembalikan semua file ke kondisi sebelum install (dipakai uninstall.sh)
restore_all() {
  local scope dst bak
  [[ -f "$MANIFEST" ]] || { log_warn "Manifest tidak ditemukan: $MANIFEST"; return 0; }
  while IFS=$'\t' read -r scope dst bak; do
    [[ -n "$dst" ]] || continue
    if [[ "$bak" != "-" && -e "$bak" ]]; then
      if [[ "$scope" == root ]]; then sudo cp -a "$bak" "$dst"; else cp -a "$bak" "$dst"; fi
      log_ok "dipulihkan: $dst"
    else
      if [[ "$scope" == root ]]; then sudo rm -f "$dst"; else rm -f "$dst"; fi
      log_ok "dihapus   : $dst"
    fi
  done < <(tac "$MANIFEST")
  mv -f "$MANIFEST" "$MANIFEST.removed-$(date +%s)"
}

# deploy_tree_raw <srcdir> <dstdir> [mode=644] [scope=user|root] — salin apa adanya (tema berisi video/font)
deploy_tree_raw() {
  local srcdir="$1" dstdir="$2" mode="${3:-644}" scope="${4:-user}" f rel
  while IFS= read -r -d '' f; do
    rel="${f#"$srcdir"/}"
    deploy_raw "$f" "$dstdir/$rel" "$mode" "$scope"
  done < <(find "$srcdir" -type f -print0 | sort -z)
}
