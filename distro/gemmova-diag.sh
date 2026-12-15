#!/bin/sh
# gemmova-diag: kumpulkan info boot dan GPU jadi satu tampilan untuk difoto; tersimpan juga di ~/diag.txt
sudo -v || exit 1
{
echo "== waktu"
systemd-analyze 2>&1 | head -2
systemd-analyze blame 2>/dev/null | head -5
echo "== kernel"
sudo dmesg | grep -E "Run /init|BTRFS info.*using|SATA link up|nouveau|nvidia|NVRM" | head -14
echo "== cmdline"
cat /proc/cmdline
echo "== loader"
cat /boot/loader/loader.conf
echo "== initramfs"
grep HOOKS /etc/mkinitcpio.conf.d/gemmova.conf
ls -lh /boot/vmlinuz-linux /boot/initramfs-linux.img
echo "== gpu"
lspci -nnk | grep -A3 -E "VGA|3D"
echo "== error"
sudo journalctl -b -p err --no-pager 2>/dev/null | head -12
} 2>&1 | tee "$HOME/diag.txt" | less
