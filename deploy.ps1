# Kopiuje NeedsMod (Lua) do zainstalowanej gry i wylacza RuneSchema (niepotrzebne od wersji z pakiem; blokuje budowanie
# na serwerze dedykowanym). Uruchom: powershell -ExecutionPolicy Bypass -File deploy.ps1 [-GameDir ...]
# Pak z assetami (zzz_NeedsMod_P.*) wgrywa sie osobno przy zamknietej grze - patrz README.md.
param(
    [string]$GameDir = "D:\SteamLibrary\steamapps\common\RSDragonwilds"
)
$ErrorActionPreference = "Stop"
$src = Split-Path -Parent $MyInvocation.MyCommand.Path
$win64 = Join-Path $GameDir "RSDragonwilds\Binaries\Win64"
$mods = Join-Path $win64 "ue4ss\Mods"
if (-not (Test-Path $mods)) { throw "Brak folderu ue4ss\Mods w $win64 - zainstaluj UE4SS najpierw." }

# 1. Lua mod
$dst = Join-Path $mods "NeedsMod"
New-Item -ItemType Directory -Force $dst | Out-Null
foreach ($name in @("Scripts", "Art")) {
    $to = Join-Path $dst $name
    if (Test-Path $to) { Remove-Item -Recurse -Force $to }
    Copy-Item -Recurse (Join-Path $src "NeedsMod\$name") $to
}
foreach ($file in @("enabled.txt", "version.txt")) { Copy-Item (Join-Path $src "NeedsMod\$file") (Join-Path $dst $file) -Force }
New-Item -ItemType Directory -Force (Join-Path $dst "Saved") | Out-Null
Write-Host "NeedsMod -> $dst"

# 2. mods.txt: NeedsMod : 1 przed Keybinds, RuneSchema : 0, ConsoleEnablerMod : 0
$modsTxt = Join-Path $mods "mods.txt"
$lines = @(Get-Content $modsTxt)
if (-not ($lines -match "^\s*NeedsMod\s*:")) {
    $idx = [array]::IndexOf($lines, ($lines | Where-Object { $_ -match "Built-in keybinds" } | Select-Object -First 1))
    if ($idx -lt 0) { $lines += "NeedsMod : 1" } else { $lines = $lines[0..($idx-1)] + "NeedsMod : 1" + $lines[$idx..($lines.Count-1)] }
    Write-Host "mods.txt: dodano 'NeedsMod : 1'"
}
# ConsoleEnablerMod otwiera konsole UE klawiszem F10 (koliduje z NeedsMod); RuneSchema nie jest juz uzywane.
$lines = $lines | ForEach-Object {
    if ($_ -match "^\s*ConsoleEnablerMod\s*:\s*1") { "ConsoleEnablerMod : 0" }
    elseif ($_ -match "^\s*RuneSchema\s*:\s*1") { "RuneSchema : 0" }
    else { $_ }
}
Set-Content -Path $modsTxt -Value $lines -Encoding ascii

# 3. RuneSchema: plik enabled.txt wlacza mod niezaleznie od mods.txt - zmieniamy nazwe (odwracalne).
$rsEnabled = Join-Path $mods "RuneSchema\enabled.txt"
if (Test-Path $rsEnabled) { Rename-Item $rsEnabled "enabled.txt.disabled" -Force; Write-Host "RuneSchema: enabled.txt -> enabled.txt.disabled" }
$rsOld = Join-Path $mods "RuneSchema\mods\NeedsMod"
if (Test-Path $rsOld) { Remove-Item -Recurse -Force $rsOld; Write-Host "usunieto stare RuneSchema\mods\NeedsMod" }

# 4. jednorazowy mod dumpujacy z Fazy 0 - usun
$dump = Join-Path $mods "NeedsModDump"
if (Test-Path $dump) { Remove-Item -Recurse -Force $dump; Write-Host "usunieto NeedsModDump" }
Write-Host "OK"
