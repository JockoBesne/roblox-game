# Verifie tout avant un push : format, lint, build, types. Usage : .\check.ps1
# (fichier volontairement sans accents : PowerShell 5.1 les lit mal)
Set-Location $PSScriptRoot

function Invoke-Step($name, [scriptblock]$cmd) {
    & $cmd
    if ($LASTEXITCODE -ne 0) { Write-Host "`nECHEC : $name" -ForegroundColor Red; exit 1 }
}

Invoke-Step "format (stylua)" { stylua src tests }
Invoke-Step "lint (selene)" { selene src tests }
Invoke-Step "build (rojo)" { rojo build -o build.rbxl }
Invoke-Step "sourcemap (rojo)" { rojo sourcemap default.project.json -o sourcemap.json }
if (-not (Test-Path globalTypes.d.luau)) {
    Invoke-WebRequest https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau `
        -OutFile globalTypes.d.luau -UseBasicParsing
}
Invoke-Step "types (luau-lsp)" { luau-lsp analyze --sourcemap=sourcemap.json --definitions=@roblox=globalTypes.d.luau src tests }

Write-Host "`nTout est OK" -ForegroundColor Green
