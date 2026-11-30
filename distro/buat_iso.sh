#!/bin/sh
# Gemmova: buat ISO live yang boot langsung ke desktop nwm. Dijalankan sebagai root di Arch Linux:
#   sh buat_iso.sh
# Perlu paket archiso dan binari out/nwm. Hasilnya di out/iso/.
set -e
cd "$(dirname "$0")"
SUMBER="$PWD"

[ "$(id -u)" = 0 ] || { echo "run this as root"; exit 1; }
command -v mkarchiso >/dev/null || { echo "archiso is missing: pacman -S archiso"; exit 1; }
[ -f out/nwm ] || { echo "out/nwm is missing: build it first (nerx build nwm.nrx -o out/nwm)"; exit 1; }

# dikerjakan di disk Linux sendiri: izin file dan tautan tidak jalan di folder Windows
KERJA="${KERJA:-/var/tmp/gemmova}"
rm -rf "$KERJA"
mkdir -p "$KERJA"
cp -r /usr/share/archiso/configs/releng "$KERJA/profil"
P="$KERJA/profil"
A="$P/airootfs"

# ---- paket tambahan di atas profil resmi Arch
printf '%s\n' xorg-server xorg-xinit xorg-fonts-misc xterm pcmanfm mesa >> "$P/packages.x86_64"

# ---- desktop dan perintah take
install -Dm755 out/nwm "$A/usr/local/bin/nwm"
printf '#!/bin/sh\nexec pacman "$@"\n' > "$A/usr/local/bin/take"
printf 'xterm -bg "#111111" -fg "#dddddd" &\nexec nwm\n' > "$A/root/.xinitrc"
# masuk otomatis di layar pertama (bawaan profil), lalu langsung ke desktop
cat >> "$A/root/.zlogin" <<'AKHIR'

# Gemmova
if [ "$(tty)" = /dev/tty1 ]; then
    rm -f /etc/os-release
    printf 'NAME="Gemmova"\nPRETTY_NAME="Gemmova"\nID=gemmova\nID_LIKE=arch\nBUILD_ID=rolling\n' > /etc/os-release
    startx
fi
AKHIR

# ---- nama
sed -i 's/^iso_name=.*/iso_name="gemmova"/; s/^iso_label=.*/iso_label="GEMMOVA_$(date +%Y%m)"/; s/^iso_publisher=.*/iso_publisher="Gemmova"/; s/^iso_application=.*/iso_application="Gemmova Live"/' "$P/profiledef.sh"
sed -i '/^file_permissions=(/a\  ["/usr/local/bin/nwm"]="0:0:755"\n  ["/usr/local/bin/take"]="0:0:755"' "$P/profiledef.sh"
for f in "$P"/grub/*.cfg "$P"/efiboot/loader/entries/*.conf "$P"/syslinux/*.cfg; do
    [ -f "$f" ] && sed -i 's/Arch Linux install medium/Gemmova/g' "$f"
done

mkarchiso -v -w "$KERJA/kerja" -o "$KERJA/hasil" "$P"
mkdir -p "$SUMBER/out/iso"
cp "$KERJA"/hasil/*.iso "$SUMBER/out/iso/"
echo "ISO:"
ls -lh "$SUMBER/out/iso/"
