# Uruchamia lokalny serwer dedykowany Dragonwilds (D:\DragonwildsServer) z logiem w osobnym oknie.
# Pierwszy start generuje RSDragonwilds\Saved\Config\WindowsServer\DedicatedServer.ini; nasz szablon kopiuje install_mod.ps1.
$srv = "D:\DragonwildsServer"
$exe = Get-ChildItem $srv -Filter "RSDragonwilds*Server*.exe" -Recurse -Depth 3 | Select-Object -First 1
if (-not $exe) { $exe = Get-ChildItem $srv -Filter "RSDragonwilds*.exe" -Recurse -Depth 3 | Select-Object -First 1 }
if (-not $exe) { Write-Error "Brak exe serwera w $srv"; exit 1 }
Write-Host "Start: $($exe.FullName)"
Start-Process -FilePath $exe.FullName -ArgumentList "-log","-NewConsole" -WorkingDirectory $exe.DirectoryName
