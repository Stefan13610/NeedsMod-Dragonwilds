# Kopiuje pak NeedsMod (wariant WindowsServer z work/out_server_win) do ~mods lokalnego serwera i wgrywa DedicatedServer.ini.
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$srv = "D:\DragonwildsServer\RSDragonwilds"
$mods = Join-Path $srv "Content\Paks\~mods"
New-Item -ItemType Directory -Force $mods | Out-Null
Copy-Item (Join-Path $root "work\out_server_win\zzz_NeedsMod_P.*") $mods -Force
$cfgDir = Join-Path $srv "Saved\Config\WindowsServer"
New-Item -ItemType Directory -Force $cfgDir | Out-Null
# DedicatedServer.ini (z Twoim OwnerId) tworzysz z DedicatedServer.ini.example - prawdziwy plik jest w .gitignore
Copy-Item (Join-Path $PSScriptRoot "DedicatedServer.ini") (Join-Path $cfgDir "DedicatedServer.ini") -Force
Get-ChildItem $mods; Get-Content (Join-Path $cfgDir "DedicatedServer.ini")
