
$ErrorActionPreference = "Stop"

$SuiteExe = "C:\Program Files (x86)\Informatica Unix\Integra - Software de gestion empresarial\Suite.exe"
$Carpeta = "C:\EscanerIntegra_Remoto"
$ScriptAhk = Join-Path $Carpeta "EscanerIntegra_BETA.ahk"
$ServidorPy = Join-Path $Carpeta "servidor.py"
$IniciadorServidor = Join-Path $Carpeta "Iniciar_Servidor.ps1"
$UrlEstado = "http://127.0.0.1:8766/estado"

function Test-Servidor {
    try {
        $respuesta = Invoke-WebRequest -Uri $UrlEstado -TimeoutSec 2 -UseBasicParsing
        return ($respuesta.StatusCode -ge 200 -and $respuesta.StatusCode -lt 500)
    } catch {
        return $false
    }
}

function Test-AhkIniciado {
    $procesos = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue

    foreach ($p in $procesos) {
        if ($p.Name -like "AutoHotkey*.exe" -and
            $p.CommandLine -and
            $p.CommandLine.IndexOf($ScriptAhk, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            return $true
        }
    }

    return $false
}

try {
    foreach ($ruta in @($SuiteExe, $ScriptAhk, $ServidorPy, $IniciadorServidor)) {
        if (-not (Test-Path -LiteralPath $ruta -PathType Leaf)) {
            throw "No se encontró: $ruta"
        }
    }

    # 1. Iniciar el servidor si no está activo.
    if (-not (Test-Servidor)) {
        $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
        $argsServidor = "-NoProfile -ExecutionPolicy Bypass -NoExit -File `"$IniciadorServidor`""

        Start-Process -FilePath $ps -ArgumentList $argsServidor -WindowStyle Minimized

        $limite = (Get-Date).AddSeconds(30)
        while ((Get-Date) -lt $limite -and -not (Test-Servidor)) {
            Start-Sleep -Seconds 1
        }
    }

    # 2. Iniciar AutoHotkey si todavía no existe.
    if (-not (Test-AhkIniciado)) {
        Start-Process -FilePath $ScriptAhk
        Start-Sleep -Seconds 2
    }

    # 3. Abrir Suite.
    Start-Process -FilePath $SuiteExe

    if (-not (Test-Servidor)) {
        Write-Host "AVISO: el servidor no responde en /estado." -ForegroundColor Yellow
        Read-Host "Presiona Enter para cerrar"
    }
}
catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    Read-Host "Presiona Enter para cerrar"
}
