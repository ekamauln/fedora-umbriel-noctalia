#!/bin/sh
# /usr/local/bin/brave — peluncur Brave untuk sesi Wayland murni (Umbriel)
#  • --ozone-platform=wayland        : native Wayland, tanpa XWayland
#  • WebRTCPipeWireCapturer          : screen share via PipeWire/portal
#  • GTK_USE_PORTAL=1                : dialog Open/Save lewat xdg-desktop-portal (→ Luciole)
export GTK_USE_PORTAL=1
exec /usr/bin/brave-browser \
  --ozone-platform=wayland \
  --enable-features=WebRTCPipeWireCapturer \
  "$@"
