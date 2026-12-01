#!/bin/sh
# Gemmova: pasang desktop nwm dan perintah "take" di atas Arch Linux.
# Jalankan sebagai root dari folder ini:  sudo ./pasang.sh
# Perlu binari nwm di out/nwm, atau perintah "nerx" terpasang untuk membangunnya.
set -e
cd "$(dirname "$0")"

# awalan folder tujuan; kosong = sistem yang sedang jalan (dipakai untuk uji coba)
AKAR="${AKAR:-}"

[ "$(id -u)" = 0 ] || { echo "run this as root: sudo ./pasang.sh"; exit 1; }
command -v pacman >/dev/null || { echo "this script is for Arch Linux (pacman not found)"; exit 1; }

if [ ! -f out/nwm ]; then
    command -v nerx >/dev/null || { echo "out/nwm is missing and nerx is not installed"; exit 1; }
    mkdir -p out
    nerx build nwm.nrx -o out/nwm
fi

pacman -S --needed xorg-server xorg-xinit xorg-fonts-misc xterm pcmanfm libxft libxext ttf-dejavu

install -Dm755 out/nwm "$AKAR/usr/local/bin/nwm"
# supaya muncul di layar login (display manager)
mkdir -p "$AKAR/usr/share/xsessions"
printf '[Desktop Entry]\nName=Gemmova\nExec=nwm\nType=Application\n' > "$AKAR/usr/share/xsessions/gemmova.desktop"

# "take" = pacman dengan nama lain:  sudo take -S firefox
printf '#!/bin/sh\nexec pacman "$@"\n' > "$AKAR/usr/local/bin/take"
chmod 755 "$AKAR/usr/local/bin/take"

# nama sistem. /etc/os-release di Arch hanya tautan ke /usr/lib/os-release, jadi tautannya diganti file
# (kembalikan ke Arch:  ln -sf ../usr/lib/os-release /etc/os-release)
mkdir -p "$AKAR/etc"
rm -f "$AKAR/etc/os-release"
printf 'NAME="Gemmova"\nPRETTY_NAME="Gemmova"\nID=gemmova\nID_LIKE=arch\nBUILD_ID=rolling\n' > "$AKAR/etc/os-release"

echo "Gemmova is installed. Packages: sudo take -S <name>"
echo "Without a display manager: put 'exec nwm' in ~/.xinitrc, then run startx"
