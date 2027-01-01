# Builds StealTheFactory.rbxlx only. Use test.ps1 for the full check.
Set-Location $PSScriptRoot
rojo build default.project.json -o StealTheFactory.rbxlx
exit $LASTEXITCODE
