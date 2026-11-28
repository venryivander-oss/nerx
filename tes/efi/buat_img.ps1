# buat_img.ps1: bungkus program .efi jadi image disk FAT16 (16 MB) berisi EFI\BOOT\BOOTX64.EFI.
#   powershell -NoProfile -File tes\efi\buat_img.ps1 kernel.efi disk.img
param([Parameter(Mandatory)][string]$efi, [Parameter(Mandatory)][string]$img)
$data = [IO.File]::ReadAllBytes((Resolve-Path $efi))
$sek = 32768; $perKlaster = 4; $fatSek = 33; $akarSek = 32
$awalData = 1 + 2 * $fatSek + $akarSek
$d = New-Object byte[] ($sek * 512)
function Put16($o, $v) { $d[$o] = $v -band 255; $d[$o + 1] = ($v -shr 8) -band 255 }
function Put32($o, $v) { Put16 $o ($v -band 65535); Put16 ($o + 2) (($v -shr 16) -band 65535) }
function PutTeks($o, $s) { $b = [Text.Encoding]::ASCII.GetBytes($s); [Array]::Copy($b, 0, $d, $o, $b.Length) }
# boot sector
$d[0] = 0xEB; $d[1] = 0x3C; $d[2] = 0x90; PutTeks 3 "NERX    "
Put16 11 512; $d[13] = $perKlaster; Put16 14 1; $d[16] = 2; Put16 17 512; Put16 19 $sek; $d[21] = 0xF8
Put16 22 $fatSek; Put16 24 32; Put16 26 64; $d[36] = 0x80; $d[38] = 0x29; Put32 39 0x12345678
PutTeks 43 "NERX KERNEL"; PutTeks 54 "FAT16   "; $d[510] = 0x55; $d[511] = 0xAA
# Selain program, image berisi berkas contoh untuk uji baca disk: HALO.TXT dan DATA\PANJANG.TXT (lebih dari 1 klaster).
$ukK = 512 * $perKlaster
$halo = [Text.Encoding]::ASCII.GetBytes("Halo dari disk!`nBaris kedua.`n")
$panjang = [Text.Encoding]::ASCII.GetBytes(((1..150 | ForEach-Object { "baris ke-$_ dari file panjang" }) -join "`n") + "`nAKHIR`n")
$n = [int][Math]::Ceiling($data.Length / $ukK)
$kData = 4 + $n; $kHalo = $kData + 1; $kPanjang = $kHalo + 1
$nP = [int][Math]::Ceiling($panjang.Length / $ukK)
# WALL.BMP: pakai tes\efi\wallpaper.bmp kalau ada (BMP 24/32 bit), kalau tidak digambar di sini
$sendiri = Join-Path $PSScriptRoot "wallpaper.bmp"
if (Test-Path $sendiri) { $wall = [IO.File]::ReadAllBytes($sendiri) }
else {
    Add-Type -AssemblyName System.Drawing
    $bm = New-Object System.Drawing.Bitmap 640, 480, ([System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g = [System.Drawing.Graphics]::FromImage($bm); $g.SmoothingMode = "AntiAlias"
    function Warna($r, $gr, $b) { [System.Drawing.Color]::FromArgb($r, $gr, $b) }
    function Titik($xy) { for ($i = 0; $i -lt $xy.Count; $i += 2) { New-Object System.Drawing.Point $xy[$i], $xy[$i + 1] } }
    $g.PixelOffsetMode = "HighQuality"   # tanpa ini tepi kiri dan atas jadi garis samar
    # kotak gradasi dibuat sedikit lebih besar supaya warnanya tidak berulang di tepi
    $kotak = New-Object System.Drawing.Rectangle -2, -2, 644, 484
    $langit = New-Object System.Drawing.Drawing2D.LinearGradientBrush $kotak, (Warna 24 20 58), (Warna 232 128 106), 90
    $g.FillRectangle($langit, $kotak)
    $g.FillEllipse((New-Object System.Drawing.SolidBrush (Warna 255 214 140)), 400, 220, 120, 120)
    $g.FillPolygon((New-Object System.Drawing.SolidBrush (Warna 90 62 112)), [System.Drawing.Point[]](Titik @(0,370, 130,240, 250,360, 380,280, 520,385, 640,290, 640,480, 0,480)))
    $g.FillPolygon((New-Object System.Drawing.SolidBrush (Warna 52 38 82)), [System.Drawing.Point[]](Titik @(0,415, 90,335, 220,430, 330,355, 470,440, 570,370, 640,415, 640,480, 0,480)))
    $g.FillPolygon((New-Object System.Drawing.SolidBrush (Warna 24 20 44)), [System.Drawing.Point[]](Titik @(0,450, 180,405, 360,470, 500,430, 640,465, 640,480, 0,480)))
    $ms = New-Object IO.MemoryStream; $bm.Save($ms, [System.Drawing.Imaging.ImageFormat]::Bmp); $wall = $ms.ToArray()
    $g.Dispose(); $bm.Dispose()
}
$kWall = $kPanjang + $nP
$nW = [int][Math]::Ceiling($wall.Length / $ukK)
# FAT: klaster 2 = EFI, 3 = BOOT, 4.. = program, lalu DATA, HALO.TXT, PANJANG.TXT, WALL.BMP
function Rantai($o, $awal, $banyak) { for ($k = 0; $k -lt $banyak; $k++) { $v = if ($k -eq $banyak - 1) { 0xFFFF } else { $awal + $k + 1 }; Put16 ($o + 2 * ($awal + $k)) $v } }
foreach ($f in 0, 1) {
    $o = (1 + $f * $fatSek) * 512
    Put16 $o 0xFFF8; Put16 ($o + 2) 0xFFFF; Put16 ($o + 4) 0xFFFF; Put16 ($o + 6) 0xFFFF
    Rantai $o 4 $n; Rantai $o $kData 1; Rantai $o $kHalo 1; Rantai $o $kPanjang $nP; Rantai $o $kWall $nW
}
function Entri($o, $nama, $atribut, $klaster, $ukuran) { PutTeks $o $nama; $d[$o + 11] = $atribut; Put16 ($o + 26) $klaster; Put32 ($o + 28) $ukuran }
function Klaster($k) { return ($awalData + ($k - 2) * $perKlaster) * 512 }
$akar = (1 + 2 * $fatSek) * 512
Entri $akar "EFI        " 0x10 2 0
Entri ($akar + 32) "HALO    TXT" 0x20 $kHalo $halo.Length
Entri ($akar + 64) "DATA       " 0x10 $kData 0
Entri ($akar + 96) "WALL    BMP" 0x20 $kWall $wall.Length
[Array]::Copy($wall, 0, $d, (Klaster $kWall), $wall.Length)
$o = Klaster 2
Entri $o ".          " 0x10 2 0; Entri ($o + 32) "..         " 0x10 0 0; Entri ($o + 64) "BOOT       " 0x10 3 0
$o = Klaster 3
Entri $o ".          " 0x10 3 0; Entri ($o + 32) "..         " 0x10 2 0; Entri ($o + 64) "BOOTX64 EFI" 0x20 4 $data.Length
$o = Klaster $kData
Entri $o ".          " 0x10 $kData 0; Entri ($o + 32) "..         " 0x10 0 0; Entri ($o + 64) "PANJANG TXT" 0x20 $kPanjang $panjang.Length
[Array]::Copy($data, 0, $d, (Klaster 4), $data.Length)
[Array]::Copy($halo, 0, $d, (Klaster $kHalo), $halo.Length)
[Array]::Copy($panjang, 0, $d, (Klaster $kPanjang), $panjang.Length)
[IO.File]::WriteAllBytes($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($img), $d)
"image: $img ($($data.Length) byte program)"
