# Installe tout ce qu'il faut pour travailler sur le projet.
# Usage : powershell -ExecutionPolicy Bypass -File setup.ps1
# Relancable sans risque : ce qui est deja installe est saute.
# (fichier volontairement sans accents : PowerShell 5.1 les lit mal)

Set-Location $PSScriptRoot

function Test-Cmd($name) { [bool](Get-Command $name -ErrorAction SilentlyContinue) }
function Update-SessionPath {
    $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
                [Environment]::GetEnvironmentVariable("Path", "User") + ";" +
                "$HOME\.rokit\bin;$HOME\.local\bin"
}
Update-SessionPath
function Stop-Setup($msg) { Write-Host "`nECHEC : $msg" -ForegroundColor Red; exit 1 }
function Write-Step($msg) { Write-Host "`n== $msg" -ForegroundColor Cyan }
# Lance un installeur officiel dans un PowerShell separe (son eventuel "exit" ne coupe pas ce script)
function Invoke-Installer($url) { powershell -NoProfile -ExecutionPolicy Bypass -Command "irm $url | iex" }

Write-Step "GitHub CLI"
if (-not (Test-Cmd gh)) {
    winget install --id GitHub.cli -e --silent --accept-package-agreements --accept-source-agreements
    Update-SessionPath
    if (-not (Test-Cmd gh)) { Stop-Setup "installation de GitHub CLI" }
}
gh auth status *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Connexion a GitHub : une page va s'ouvrir dans le navigateur."
    gh auth login --web --git-protocol https
    if ($LASTEXITCODE -ne 0) { Stop-Setup "connexion GitHub" }
}
gh auth setup-git

Write-Step "Identite git"
if (-not (git config user.name)) { git config --global user.name (Read-Host "Ton prenom") }
if (-not (git config user.email)) { git config --global user.email (Read-Host "Ton email GitHub") }

Write-Step "Garde-fou : push direct sur main et force-push bloques"
git config core.hooksPath .githooks

Write-Step "Outils Roblox (rokit, rojo, selene, stylua)"
if (-not (Test-Cmd rokit)) {
    Invoke-Installer "https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1"
    Update-SessionPath
    if (-not (Test-Cmd rokit)) { Stop-Setup "installation de rokit" }
}
rokit install --no-trust-check
if ($LASTEXITCODE -ne 0) { Stop-Setup "rokit install" }
Update-SessionPath
# Plugin Rojo pour Studio, pris dans la release officielle ("rojo plugin install" ne trouve pas les Studio recents)
$rojoVersion = (rojo --version).Split(" ")[-1]
$pluginDir = "$env:LOCALAPPDATA\Roblox\Plugins"
New-Item -ItemType Directory -Force $pluginDir | Out-Null
try {
    Invoke-WebRequest "https://github.com/rojo-rbx/rojo/releases/download/v$rojoVersion/Rojo.rbxm" `
        -OutFile "$pluginDir\RojoManagedPlugin.rbxm" -UseBasicParsing
} catch { Stop-Setup "telechargement du plugin Rojo pour Roblox Studio" }

Write-Step "Claude Code"
if (-not (Test-Cmd claude)) {
    Invoke-Installer "https://claude.ai/install.ps1"
    Update-SessionPath
    if (-not (Test-Cmd claude)) { Stop-Setup "installation de Claude Code" }
}

Write-Host "`nTout est pret !" -ForegroundColor Green
Write-Host "Ferme et rouvre PowerShell, puis dans ce dossier :"
Write-Host "  1. rojo serve        (puis dans Roblox Studio : onglet Plugins > Rojo > Connect)"
Write-Host "  2. claude            (dans un 2e terminal, et dis-lui ce que tu veux faire)"
