# jalan_vbox.ps1: boot program .efi di VirtualBox (VM "nerx-kernel", dibuat sekali), simpan keluaran serial dan screenshot.
#   powershell -NoProfile -File tes\efi\jalan_vbox.ps1 kernel.efi folderKerja [detik]
#   tambah -jendela untuk melihat VM langsung (tidak dimatikan otomatis)
param([Parameter(Mandatory)][string]$efi, [Parameter(Mandatory)][string]$kerja, [int]$detik = 12, [switch]$jendela, [string]$ketik = "")
$ErrorActionPreference = "Continue"
$vb = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"
$vm = "nerx-kernel"
New-Item -ItemType Directory -Force $kerja | Out-Null
$kerja = (Resolve-Path $kerja).Path
$img = "$kerja\disk.img"; $vdi = "$kerja\disk.vdi"; $serial = "$kerja\serial.txt"; $layar = "$kerja\layar.png"
powershell -NoProfile -File "$PSScriptRoot\buat_img.ps1" $efi $img
if (-not ((& $vb list vms) -match "`"$vm`"")) {
    & $vb createvm --name $vm --ostype Other_64 --basefolder $kerja --register | Out-Null
    & $vb modifyvm $vm --firmware efi --memory 256 --vram 16 --nic1 none --audio-enabled off
    & $vb storagectl $vm --name SATA --add sata --portcount 1
}
& $vb storageattach $vm --storagectl SATA --port 0 --device 0 --medium none 2>$null
if (Test-Path $vdi) { & $vb closemedium disk $vdi --delete 2>$null; Remove-Item $vdi -ErrorAction SilentlyContinue }
& $vb convertfromraw $img $vdi --format VDI | Out-Null
Remove-Item $serial -ErrorAction SilentlyContinue
& $vb modifyvm $vm --uart1 0x3F8 4 --uartmode1 file $serial
& $vb storageattach $vm --storagectl SATA --port 0 --device 0 --type hdd --medium $vdi
if ($jendela) { & $vb startvm $vm --type gui | Out-Null; "VM dibuka; tutup jendelanya (Power off) kalau sudah."; return }
& $vb startvm $vm --type headless | Out-Null
Start-Sleep $detik
if ($ketik) {
    # tiap bagian dipisah "|" diketik lalu ditekan Enter
    foreach ($baris in $ketik.Split("|")) {
        & $vb controlvm $vm keyboardputstring $baris
        & $vb controlvm $vm keyboardputscancode 1c 9c
        Start-Sleep 2
    }
}
& $vb controlvm $vm screenshotpng $layar
& $vb controlvm $vm poweroff 2>$null
"--- serial"
if (Test-Path $serial) { Get-Content $serial }
"--- layar: $layar"
