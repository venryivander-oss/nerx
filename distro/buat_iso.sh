#!/bin/sh
# Gemmova: buat ISO live yang boot langsung ke desktop nwm. Dijalankan sebagai root di Arch Linux:
#   sh buat_iso.sh
# Perlu paket archiso dan binari Linux di out/: nwm, take, mova, ezsh (nerx build X.nrx -o out/X),
# gemmova-splash (nerx build splash.nrx -o out/gemmova-splash), gemmova-install (nerx build install.nrx -o out/gemmova-install) dan nerx-linux (dari folder src: nerx build nrxc.nrx -o ../distro/out/nerx-linux).
# Hasilnya di out/iso/.
set -e
cd "$(dirname "$0")"
SUMBER="$PWD"

[ "$(id -u)" = 0 ] || { echo "run this as root"; exit 1; }
command -v mkarchiso >/dev/null || { echo "archiso is missing: pacman -S archiso"; exit 1; }
for b in nwm take mova ezsh gemmova-splash gemmova-install nerx-linux; do
    [ -f "out/$b" ] || { echo "out/$b is missing: build it first (see the comments at the top)"; exit 1; }
done

# dikerjakan di disk Linux sendiri: izin file dan tautan tidak jalan di folder Windows
KERJA="${KERJA:-/var/tmp/gemmova}"
rm -rf "$KERJA"
mkdir -p "$KERJA"
cp -r /usr/share/archiso/configs/releng "$KERJA/profil"
P="$KERJA/profil"
A="$P/airootfs"

# ---- paket tambahan di atas profil resmi Arch
printf '%s\n' xorg-server xorg-xinit xorg-fonts-misc xterm pcmanfm mesa ttf-dejavu >>"$P/packages.x86_64"
# driver NVIDIA resmi (modul terbuka: GeForce GTX 16xx / RTX ke atas). Paket ini mem-blacklist nouveau.
printf '%s\n' nvidia-open nvidia-utils >>"$P/packages.x86_64"

# ---- bawaan Arch buat rescue / pasang manual yang tidak dipakai Gemmova (bisa dipasang lagi lewat take)
for p in vim grub modemmanager usb_modeswitch wvdial nmap sequoia-sq openpgp-card-tools archinstall \
    cloud-init clonezilla partclone partimage fsarchiver mc lynx irssi lftp tcpdump darkhttpd bind bcachefs-tools; do
    sed -i "/^$p\$/d" "$P/packages.x86_64"
done
rm -rf "$A/etc/systemd/system/cloud-init.target.wants" "$A/etc/systemd/system/multi-user.target.wants/ModemManager.service" \
    "$A/etc/systemd/system/dbus-org.freedesktop.ModemManager1.service"
# panduan pasang Arch (butuh lynx) dan pesan sambutan yang menyebutnya
rm -f "$A/usr/local/bin/Installation_guide" "$A/etc/motd"
sed -i '/Installation_guide/d' "$P/profiledef.sh"

# ---- desktop, take, mova (mova belum jadi init, baru ikut dibawa), dan compiler Nerx
install -Dm755 out/nwm "$A/usr/local/bin/nwm"
install -Dm755 out/take "$A/usr/local/bin/take"
install -Dm755 out/mova "$A/usr/local/bin/mova"
install -Dm755 out/ezsh "$A/usr/local/bin/ezsh"
# daftar shell resmi (chsh hanya mau yang tercatat); berkas ini menggantikan bawaan paket filesystem, jadi isinya lengkap
printf '# Pathnames of valid login shells.\n# See shells(5) for details.\n\n/bin/sh\n/bin/bash\n/bin/rbash\n/usr/bin/sh\n/usr/bin/bash\n/usr/bin/rbash\n/usr/bin/systemd-home-fallback-shell\n/bin/zsh\n/usr/bin/zsh\n/usr/local/bin/ezsh\n' > "$A/etc/shells"
# supaya script dengan #!/bin/ezsh jalan (/bin = /usr/bin)
mkdir -p "$A/usr/bin" && ln -sf ../local/bin/ezsh "$A/usr/bin/ezsh"
install -Dm755 out/gemmova-install "$A/usr/local/bin/gemmova-install"
install -Dm755 gemmova-diag.sh "$A/usr/local/bin/gemmova-diag"
sed -i '/^file_permissions=(/a\  ["/usr/local/bin/gemmova-diag"]="0:0:755"' "$P/profiledef.sh"
# di bawah mova, reboot dan poweroff milik systemd menolak: teruskan ke mova
for c in reboot poweroff; do
    printf '#!/bin/sh\n[ "$(cat /proc/1/comm)" = mova ] && exec mova %s\nexec /usr/bin/%s "$@"\n' $c $c > "$A/usr/local/bin/$c"
    sed -i "/^file_permissions=(/a\\  [\"/usr/local/bin/$c\"]=\"0:0:755\"" "$P/profiledef.sh"
done
cp -r mova "$A/etc/mova"
install -Dm755 out/nerx-linux "$A/usr/local/lib/nerx/nerx"
cp ../src/prelude.nrx ../src/pustaka.nrx "$A/usr/local/lib/nerx/"
cp -r ../src/lib "$A/usr/local/lib/nerx/lib"
printf '#!/bin/sh\nexec /usr/local/lib/nerx/nerx "$@"\n' > "$A/usr/local/bin/nerx"
# contoh untuk take apply
mkdir -p "$A/etc/gemmova"
printf '# take apply\nbe packages list string\n# add(packages, "firefox")\n' > "$A/etc/gemmova/system.nrx"
printf 'xterm -bg "#1e1e2e" -fg "#cdd6f4" -cr "#b4befe" -fa Monospace -fs 11 -b 12 -e sh -c "echo To install Gemmova, type: gemmova-install; exec ezsh" &\nexec nwm\n' > "$A/root/.xinitrc"
# ezsh shell bawaan: root live memakainya, dan ~/.ezprofile-nya menyalakan desktop di layar pertama
sed -i 's#^\(root:.*:\)/usr/bin/zsh$#\1/usr/local/bin/ezsh#' "$A/etc/passwd"
grep -q '^root:.*:/usr/local/bin/ezsh$' "$A/etc/passwd" || { echo "could not set ezsh as the root shell"; exit 1; }
cat > "$A/root/.ezprofile" <<'AKHIR'
# Gemmova: layar pertama langsung ke desktop
if $(tty) == /dev/tty1:
    ~/.automated_script.sh
    /usr/bin/rm -f /etc/os-release
    printf 'NAME="Gemmova"\nPRETTY_NAME="Gemmova"\nID=gemmova\nID_LIKE=arch\nBUILD_ID=rolling\n' > /etc/os-release
    startx > /tmp/startx.log 2>&1
AKHIR
# masuk otomatis di layar pertama (bawaan profil), lalu langsung ke desktop
cat >> "$A/root/.zlogin" <<'AKHIR'

# Gemmova
if [ "$(tty)" = /dev/tty1 ]; then
    rm -f /etc/os-release
    printf 'NAME="Gemmova"\nPRETTY_NAME="Gemmova"\nID=gemmova\nID_LIKE=arch\nBUILD_ID=rolling\n' > /etc/os-release
    startx
fi
AKHIR

# ---- boot: bawaan profil menunggu jam tersinkron dari internet (39 detik di VirtualBox)
ln -sf /dev/null "$A/etc/systemd/system/systemd-time-wait-sync.service"
# cache pustaka sudah dibuat saat ISO dirakit, tidak perlu disusun ulang tiap boot
ln -sf /dev/null "$A/etc/systemd/system/ldconfig.service"
# kunci paket disiapkan 10 detik setelah nyala, supaya desktop tidak menunggunya
rm "$A/etc/systemd/system/multi-user.target.wants/pacman-init.service"
printf '[Unit]\nDescription=Initialize the pacman keyring shortly after boot\n\n[Timer]\nOnActiveSec=10\nAccuracySec=1\n' > "$A/etc/systemd/system/pacman-init.timer"
mkdir -p "$A/etc/systemd/system/timers.target.wants"
ln -sf ../pacman-init.timer "$A/etc/systemd/system/timers.target.wants/pacman-init.timer"

# ---- loading screen: hook initramfs + parameter kernel. Entri "with speech" tetap menampilkan teks.
install -Dm755 out/gemmova-splash "$A/usr/local/bin/gemmova-splash"
install -Dm644 initcpio/install/gemmova-splash "$A/etc/initcpio/install/gemmova-splash"
install -Dm644 initcpio/hooks/gemmova-splash "$A/etc/initcpio/hooks/gemmova-splash"
sed -i '/^HOOKS=/s/(base /(base gemmova-splash /' "$A/etc/mkinitcpio.conf.d/archiso.conf"
grep -q '^HOOKS=.*gemmova-splash' "$A/etc/mkinitcpio.conf.d/archiso.conf" || { echo "could not add the splash hook"; exit 1; }
sed -i '/^file_permissions=(/a\  ["/usr/local/bin/gemmova-splash"]="0:0:755"' "$P/profiledef.sh"
SENYAP="quiet splash loglevel=3 systemd.show_status=false rd.udev.log_level=3"
sed -i "/^options /s/\$/ $SENYAP/" "$P/efiboot/loader/entries/01-archiso-linux.conf"
sed -i "0,/^APPEND /s/^APPEND .*/& $SENYAP/" "$P/syslinux/archiso_sys-linux.cfg"

# ---- nama
echo gemmova > "$A/etc/hostname"
sed -i 's/^iso_name=.*/iso_name="gemmova"/; s/^iso_label=.*/iso_label="GEMMOVA_$(date +%Y%m)"/; s/^iso_publisher=.*/iso_publisher="Gemmova"/; s/^iso_application=.*/iso_application="Gemmova Live"/' "$P/profiledef.sh"
sed -i '/^file_permissions=(/a\  ["/usr/local/bin/nwm"]="0:0:755"\n  ["/usr/local/bin/take"]="0:0:755"\n  ["/usr/local/bin/mova"]="0:0:755"\n  ["/usr/local/bin/ezsh"]="0:0:755"\n  ["/usr/local/bin/gemmova-install"]="0:0:755"\n  ["/usr/local/bin/nerx"]="0:0:755"\n  ["/usr/local/lib/nerx/nerx"]="0:0:755"' "$P/profiledef.sh"
# initramfs live: zstd (bawaan archiso xz -9e, ISO sedikit lebih kecil tapi buka-nya ~1,9 dtk di PC asli)
C="$A/etc/mkinitcpio.conf.d/archiso.conf"
[ -f "$C" ] && sed -i 's/^COMPRESSION=.*/COMPRESSION="zstd"/; /^COMPRESSION_OPTIONS=/d' "$C"
for f in "$P"/grub/*.cfg "$P"/efiboot/loader/entries/*.conf "$P"/syslinux/*.cfg; do
    [ -f "$f" ] && sed -i 's/Arch Linux install medium/Gemmova/g' "$f"
done

mkarchiso -v -w "$KERJA/kerja" -o "$KERJA/hasil" "$P"
mkdir -p "$SUMBER/out/iso"
cp "$KERJA"/hasil/*.iso "$SUMBER/out/iso/"
echo "ISO:"
ls -lh "$SUMBER/out/iso/"
