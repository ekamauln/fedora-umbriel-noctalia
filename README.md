# fedora-umbriel-noctalia

Installer satu-perintah untuk mengubah **Fedora Everything 45 (minimal)** menjadi desktop Wayland siap pakai:

| Komponen | Peran | Sumber paket |
|---|---|---|
| **Umbriel** | compositor (layout scrolling ala niri) | Terra `umbriel-nightly` |
| **Noctalia v5** | shell: bar, launcher, panel, lock, OSD, screenshot | repo Fedora `noctalia` |
| **Luciole** | file manager + file picker portal | Terra `luciole-nightly` |
| **SDDM** | login manager, greeter Wayland, tema **MangaLofi** | Fedora |
| kitty · fish · starship | terminal, shell, prompt | Fedora |
| **Brave** | browser, wrapper Wayland murni | repo Brave |

Tema **MangaLofi** (calm · warm · lofi) diambil dari `DESIGN.md`: espresso `#121118`, amber `#e28743`, lavender `#b39ddb`, Plus Jakarta Sans + JetBrains Mono.

## Pakai

```bash
# sebagai USER BIASA (punya sudo), bukan root
./install.sh              # interaktif
./install.sh --yes --reboot
./install.sh --dry-run    # lihat rencana tanpa mengubah apa pun
```

Opsi: `--gpu auto|amd|intel|nvidia` · `--with-steam` · `--with-optional` (btop, ripgrep, mpv, …) · `--no-xwayland` · `--no-upgrade` · `--only 3,4` · `--skip 6` · `--allow-secureboot`.
Aman dijalankan ulang (idempoten). Config yang sudah ada dan **berbeda** dibackup ke `~/.local/share/fedora-umbriel/backups/<waktu>/`. Log: `~/.local/state/fedora-umbriel/install.log`.

Setelah itu: reboot → login SDDM → sesi **Umbriel** sudah terpilih.

| Perintah | Fungsi |
|---|---|
| `./scripts/verify.sh` | cek program, sesi, sintaks TOML, portal, font, layanan |
| `./update.sh` | upgrade paket inti (Terra nightly) + `umbriel config validate` |
| `./update.sh --redeploy` | + tulis ulang config dari repo ini |
| `./uninstall.sh` | pulihkan config awal (`--packages`, `--disable-sddm` opsional) |

## Struktur

```
install.sh · uninstall.sh · update.sh
scripts/   common · detect · packages · backup · verify
modules/   01-system 02-repositories 03-umbriel 04-noctalia 05-portal
           06-sddm 07-luciole 08-terminal 09-theming 10-gpu 11-monitors
configs/   umbriel noctalia sddm kitty fish starship  (+ luciole portal gtk system)
packages/  fedora-45.txt (seksi; !nama = wajib) · optional.txt
```

## Layout per workspace

Default global **scrolling**; workspace posisi 2 memakai **stacking** (`[[workspace]] index = 2` di `config.toml`). Ganti saat jalan lewat aksi `workspace-set-layout`:

| Keybind | Fungsi |
|---|---|
| `Mod+Y` | siklus scrolling → dwindle → master → stacking |
| `Mod+Shift+Y` | bolak-balik scrolling ⇄ stacking |
| `Mod+Alt+1…4` | langsung ke scrolling / dwindle / master / stacking |

Di stacking semua jendela mengambang; `window-toggle-floating` (`Mod+T`) hanya bekerja di layout tiling. Aksi seperti `Mod+R` (lebar kolom) menyesuaikan diri dengan layout aktif.

## Tema SDDM tambahan (qylock)

```bash
./sddm-theme.sh list                      # daftar tema qylock (hanya metadata yang diunduh)
./sddm-theme.sh install R1999_1           # pasang & aktifkan   (opsi: --cursor-patch, --no-deps, --no-activate)
./sddm-theme.sh test R1999_1              # coba di jendela biasa dulu, lihat error QML di terminal
./sddm-theme.sh codecs                    # kodek H.264 (RPM Fusion) untuk tema berlatar video
./sddm-theme.sh reset                     # kembali ke MangaLofi (hapus 30-theme.conf)
```
Tema disalin ke `/usr/share/sddm/themes/qylock-<nama>` dan diaktifkan lewat `/etc/sddm.conf.d/30-theme.conf`. `sddm.sh` milik qylock **tidak** dipakai (ditulis untuk Arch, mengedit `/etc/sddm.conf`).
- 24 dari 42 tema berlatar video H.264 (`avc1`); `ffmpeg-free` Fedora diduga tidak membawa H.264 → jalankan `codecs`. Tema tanpa video: clockwork, field, girl-coffee, girl-pillow, man-bicycle, material-you(-dark), minecraft, nier-automata, ninesols, ninja_gaiden, nothing, osu, osumania, skyrim, terraria, windows_7, women-umbrella.
- Pointer di greeter Weston bisa tak terlihat; bila terjadi, pasang ulang dengan `--cursor-patch`.
- Bila modul `SddmComponents` tidak ada di sistem, import yang hanya dipakai `TextConstants` (tak terpakai) dibuang otomatis.

## Dual monitor

```bash
./monitors.sh list                 # di dalam sesi Umbriel: nama, mode, posisi, urutan kiri→kanan
./monitors.sh swap                 # balik kiri↔kanan   (atau: arrange DP-1 HDMI-A-1 = kiri→kanan)
./monitors.sh save                 # simpan layout yang sedang tampil (mis. hasil menyeret di wdisplays)
./monitors.sh greeter DP-1         # layar login SDDM hanya di DP-1
./monitors.sh greeter-reset        # kembalikan layar login ke bawaan
```
- **Umbriel:** tanpa pengaturan, monitor diurutkan otomatis kiri→kanan menurut urutan internal (bisa terbalik dari susunan fisik). Helper menulis `~/.config/umbriel/outputs.toml` (di-include dari `config.toml`), memvalidasi dengan `umbriel config validate`, lalu reload otomatis; bila ditolak, file lama dikembalikan.
- **SDDM:** greeter berjalan di Weston, yang tidak punya pengaturan posisi monitor. Solusinya layar login ditampilkan di **satu monitor pilihan**, yang lain dimatikan di greeter lewat `/etc/sddm/weston.ini` (`mode=off`). Berlaku di boot berikutnya.
- Alternatif GUI: `wdisplays` (seret & atur, live) lalu `./monitors.sh save` agar permanen; plugin komunitas Noctalia *umbriel-monitor-control* juga menulis ke config Umbriel.

## Keybind niri → Umbriel

Semua bind dari `keybinds.kdl` dipertahankan (chord sama). Sumber: `configs/umbriel/keybinds.toml`.

| niri | Umbriel |
|---|---|
| `focus-column-or-monitor-left/right` | `window-focus-or-output-left/right` |
| `focus-column-left/right` · `focus-window-up/down` | `window-focus-left/right` · `window-focus-up/down` (panah ↑/↓ kini pindah workspace; fokus atas/bawah di `Mod+K/J`) |
| `move-column-*` · `move-window-up/down` | `column-move-*` · `window-move-up/down` |
| `focus-monitor-*` · `move-column-to-monitor-*` | `output-focus-*` · `column-move-to-output-*` |
| `focus-workspace N` · `move-column-to-workspace N` | `workspace-switch N` · `column-move-to-workspace N` |
| `focus-workspace-down/up` (wheel) | `workspace-next/previous` + `cooldown_ms = 150` |
| `focus-workspace-previous` | `workspace-focus-last` |
| `switch-preset-column-width` | `window-cycle-primary-extent` |
| `set-column-width "±10%"` · `set-window-height` | `window-modify-primary/secondary-extent ±0.1` |
| `maximize-column` · `fullscreen-window` · `maximize-window-to-edges` | `window-toggle-maximize` · `-fullscreen` · `-maximize-to-edges` |
| `toggle-column-tabbed-display` · `toggle-window-floating` | `column-toggle-tabbed` · `window-toggle-floating` |
| `toggle-overview` · `quit` · `power-off-monitors` | `overview-toggle` · `session-quit` · `dpms-off` |
| `show-hotkey-overlay` | `cheatsheet-toggle` |
| `toggle-keyboard-shortcuts-inhibit` | `shortcuts-inhibit-toggle` (`allow_when_inhibited`) |
| `screenshot` / `-screen` / `-window` | `noctalia msg screenshot-region` / `-fullscreen` / `-window` |

**Pendekatan (tidak persis sama):** `Mod+Ctrl+F` (expand-column-to-available-width → lebar kolom 100%), `Mod+Period` (expel-window-from-column → `window-consume-or-expel-right`).
**Tanpa padanan di Umbriel:** `Mod+Ctrl+R` (reset-window-height) dan `Mod+Ctrl+C` (center-visible-columns) — dikomentari di file.
Panel Noctalia (`noctalia msg …`) dan media/brightness tidak berubah.

## Catatan penting

- **Umbriel & Luciole dari Terra berstatus nightly.** Skema config bisa berubah antar-build; `update.sh` dan `verify.sh` menjalankan `umbriel config validate` untuk mendeteksinya.
- **Nama paket portal Umbriel** di Terra belum bisa saya pastikan. Modul 03 mencoba `xdg-desktop-portal-umbriel-nightly`, `…-umbriel`, `…-umbriel-git`. Bila tidak ada, screen share portal belum jalan dan `verify.sh` memberi peringatan; cek `dnf search umbriel`.
- **XWayland aktif secara default** (`general.xwayland = true`, via `xwayland-satellite`): app X11/xcb seperti Navicat AppImage dan Steam butuh ini, dan `QT_QPA_PLATFORM=wayland;xcb` membuat Qt memakai Wayland dulu lalu jatuh ke xcb. Untuk Wayland murni: `./install.sh --no-xwayland`.
- **Entri sesi SDDM:** dipakai dari paket Umbriel; bila tidak ada, modul 06 membuat `/usr/share/wayland-sessions/umbriel.desktop` (`Exec=start-umbriel`).
- **Dual-monitor:** `umbriel outputs`, lalu isi `[output.<nama>]` di `~/.config/umbriel/config.toml` (contoh ada di file).
- **GPU:** `--gpu auto` (default) mendeteksi vendor dari sysfs. AMD/Intel memakai Mesa (tanpa paket tambahan). **NVIDIA** (`--gpu nvidia`, atau terdeteksi otomatis): RPM Fusion → `akmod-nvidia` + `xorg-x11-drv-nvidia-cuda` (hanya `nvidia-smi` & NVENC/NVDEC, **bukan** CUDA toolkit) + `libva-nvidia-driver`; modul dibangun untuk kernel terbaru dan diverifikasi dengan `modinfo` **sebelum** script selesai; kernel args `nvidia-drm.modeset=1` + blacklist nouveau. Bila build gagal, script berhenti dan meminta jangan reboot.
- **Secure Boot + NVIDIA:** bila Secure Boot aktif, script berhenti di awal (modul tak bertanda tangan = layar hitam). Matikan Secure Boot, atau siapkan kunci MOK (rpmfusion.org/Howto/Secure Boot) lalu pakai `--allow-secureboot`.
- **Steam (`--with-steam`):** dari RPM Fusion nonfree + pustaka 32-bit. Steam butuh X11, jadi XWayland harus aktif (sudah default; `--with-steam` mengesampingkan `--no-xwayland`).
- **Font** JetBrains Mono & Plus Jakarta Sans: dari dnf bila ada, selain itu diunduh dari repo google/fonts ke `/usr/local/share/fonts` (agar terbaca greeter SDDM).
- Konfigurasi Noctalia hanya berisi kunci terdokumentasi (`[theme]`, `[wallpaper]`); bar/dock/widget diatur lewat GUI (`Mod+Shift+S`).
