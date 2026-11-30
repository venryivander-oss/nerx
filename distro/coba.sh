#!/bin/sh
# coba desktop Gemmova (nwm) di dalam sebuah jendela (Xephyr), tanpa mengganti desktop yang sedang dipakai.
# Memakai Alt sebagai tombol utama karena tombol Windows ditangkap sistem tuan rumah.
cd "$(dirname "$0")" || exit 1
Xephyr :2 -screen 1024x768 -title "Gemmova (tutup jendela ini untuk keluar)" >/dev/null 2>&1 &
X=$!
sleep 1
cp out/nwm /tmp/nwm && chmod +x /tmp/nwm
DISPLAY=:2 xterm -bg '#111111' -fg '#dddddd' >/dev/null 2>&1 &
DISPLAY=:2 NWM_MOD=alt /tmp/nwm
kill $X 2>/dev/null
