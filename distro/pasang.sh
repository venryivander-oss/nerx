#!/bin/sh
# pasang desktop nwm di Arch Linux. Jalankan sebagai root dari folder ini:  sudo ./pasang.sh
# Perlu binari nwm di out/nwm, atau perintah "nerx" terpasang untuk membangunnya.
set -e
cd "$(dirname "$0")"

# nama lain untuk pacman (kosong = belum ada)
ALIAS_PAKET=""

[ "$(id -u)" = 0 ] || { echo "run this as root: sudo ./pasang.sh"; exit 1; }
command -v pacman >/dev/null || { echo "this script is for Arch Linux (pacman not found)"; exit 1; }

if [ ! -f out/nwm ]; then
    command -v nerx >/dev/null || { echo "out/nwm is missing and nerx is not installed"; exit 1; }
    mkdir -p out
    nerx build nwm.nrx -o out/nwm
fi

pacman -S --needed xorg-server xorg-xinit xorg-fonts-misc xterm pcmanfm

install -Dm755 out/nwm /usr/local/bin/nwm
# supaya muncul di layar login (display manager)
mkdir -p /usr/share/xsessions
printf '[Desktop Entry]\nName=nwm\nExec=nwm\nType=Application\n' > /usr/share/xsessions/nwm.desktop

if [ -n "$ALIAS_PAKET" ]; then
    printf '#!/bin/sh\nexec pacman "$@"\n' > "/usr/local/bin/$ALIAS_PAKET"
    chmod 755 "/usr/local/bin/$ALIAS_PAKET"
fi

echo "done. Without a display manager: put 'exec nwm' in ~/.xinitrc, then run startx"
