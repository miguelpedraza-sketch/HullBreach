<# :
@echo off
title Hull Breach
set "HB_SELF=%~f0"
set "HB_ARGS=%*"
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((Get-Content -LiteralPath $env:HB_SELF -Raw -Encoding UTF8)))"
exit /b %errorlevel%
#>
# Un solo archivo: instala o actualiza Hull Breach a la última versión publicada y lo abre.
# No usa la API de GitHub (sin límite de consultas): lee la redirección de /releases/latest.
$ErrorActionPreference = 'Stop'
$repo    = 'miguelpedraza-sketch/HullBreach'
$raiz    = Join-Path $env:LOCALAPPDATA 'HullBreach'   # carpeta propia: el .bat puede estar en cualquier sitio
$destino = Join-Path $raiz 'Game'
$tmp     = Join-Path $raiz 'Game.tmp'
$zip     = Join-Path $raiz 'update.zip'
$sinJugar = "$env:HB_ARGS" -match '-SinJugar'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

try {
    Write-Host 'Buscando la última versión...'
    $verFile = Join-Path $destino 'version.txt'
    $exe     = Join-Path $destino 'HullBreach.exe'
    $instalada = if ((Test-Path $verFile) -and (Test-Path $exe)) { (Get-Content $verFile -Raw).Trim() } else { $null }

    $req = [Net.HttpWebRequest]::Create("https://github.com/$repo/releases/latest")
    $req.Method = 'HEAD'; $req.AllowAutoRedirect = $false; $req.UserAgent = 'HullBreachInstaller'
    $resp = $req.GetResponse(); $loc = $resp.Headers['Location']; $resp.Close()
    if (-not $loc -or $loc -notmatch '/tag/(.+)$') { throw 'No se pudo leer la última versión.' }
    $tag = [Uri]::UnescapeDataString($Matches[1]).Trim()
    $ver = $tag.TrimStart('v', 'V')
    $url = "https://github.com/$repo/releases/download/$tag/HullBreach-$ver.zip"

    if ($instalada -eq $tag) {
        Write-Host "Ya tienes la última versión ($ver)."
    } else {
        if (Get-Process HullBreach -ErrorAction SilentlyContinue) { throw 'Cierra el juego antes de actualizar.' }
        New-Item -ItemType Directory -Force $raiz | Out-Null
        Write-Host "Descargando Hull Breach $ver (la primera vez tarda unos minutos)..."
        if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
            & curl.exe -L --fail -# -o $zip $url
            if ($LASTEXITCODE -ne 0) { throw "La descarga falló (código $LASTEXITCODE)." }
        } else {
            (New-Object Net.WebClient).DownloadFile($url, $zip)
        }

        Write-Host 'Instalando...'
        if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
        New-Item -ItemType Directory $tmp | Out-Null
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $tmp)
        Set-Content -Path (Join-Path $tmp 'version.txt') -Value $tag -NoNewline
        if (Test-Path $destino) { Remove-Item $destino -Recurse -Force }
        Move-Item $tmp $destino
        Remove-Item $zip -Force -ErrorAction SilentlyContinue
        Write-Host "Listo: Hull Breach $ver instalado."
    }

    if (-not $sinJugar) { Write-Host 'Abriendo el juego...'; Start-Process $exe -WorkingDirectory $destino }
}
catch {
    Write-Host ''
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    Read-Host 'Pulsa Enter para cerrar'
    exit 1
}
