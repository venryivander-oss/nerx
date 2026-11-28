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
# FAT: klaster 2 = EFI, 3 = BOOT, 4.. = program, lalu DATA, HALO.TXT, PANJANG.TXT
function Rantai($o, $awal, $banyak) { for ($k = 0; $k -lt $banyak; $k++) { $v = if ($k -eq $banyak - 1) { 0xFFFF } else { $awal + $k + 1 }; Put16 ($o + 2 * ($awal + $k)) $v } }
foreach ($f in 0, 1) {
    $o = (1 + $f * $fatSek) * 512
    Put16 $o 0xFFF8; Put16 ($o + 2) 0xFFFF; Put16 ($o + 4) 0xFFFF; Put16 ($o + 6) 0xFFFF
    Rantai $o 4 $n; Rantai $o $kData 1; Rantai $o $kHalo 1; Rantai $o $kPanjang $nP
}
function Entri($o, $nama, $atribut, $klaster, $ukuran) { PutTeks $o $nama; $d[$o + 11] = $atribut; Put16 ($o + 26) $klaster; Put32 ($o + 28) $ukuran }
function Klaster($k) { return ($awalData + ($k - 2) * $perKlaster) * 512 }
$akar = (1 + 2 * $fatSek) * 512
Entri $akar "EFI        " 0x10 2 0
Entri ($akar + 32) "HALO    TXT" 0x20 $kHalo $halo.Length
Entri ($akar + 64) "DATA       " 0x10 $kData 0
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
