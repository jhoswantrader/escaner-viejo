
$ErrorActionPreference = "Stop"

$Carpeta = "C:\EscanerIntegra_Remoto"
$Servidor = Join-Path $Carpeta "servidor.py"

Set-Location -LiteralPath $Carpeta

if (-not (Test-Path -LiteralPath $Servidor)) {
    Write-Host "No existe: $Servidor" -ForegroundColor Red
    Read-Host "Presiona Enter para cerrar"
    exit 1
}

Write-Host "Iniciando servidor Escáner Integra..." -ForegroundColor Cyan
Write-Host "Carpeta: $Carpeta"

& py -u $Servidor

Write-Host ""
Write-Host "El servidor se ha detenido." -ForegroundColor Yellow
Read-Host "Presiona Enter para cerrar"
