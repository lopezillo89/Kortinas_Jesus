param([int]$Port = 8080)

# Servidor estático mínimo para desarrollo local (sin Node ni Python).
# Sirve la carpeta public/ (lo mismo que publica Vercel) y guarda las
# solicitudes del formulario en solicitudes.csv, fuera de public/.
$root = Join-Path $PSScriptRoot 'public'
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "Sirviendo $root en http://localhost:$Port/ (Ctrl+C para parar)"

$types = @{
  '.html' = 'text/html; charset=utf-8'; '.css' = 'text/css; charset=utf-8'
  '.js' = 'application/javascript; charset=utf-8'; '.json' = 'application/json'
  '.png' = 'image/png'; '.jpg' = 'image/jpeg'; '.jpeg' = 'image/jpeg'
  '.svg' = 'image/svg+xml'; '.webp' = 'image/webp'; '.ico' = 'image/x-icon'
  '.md' = 'text/plain; charset=utf-8'
}

$csvPath = Join-Path $PSScriptRoot 'solicitudes.csv'

function Write-Json($res, [int]$status, $obj) {
  $res.StatusCode = $status
  $res.ContentType = 'application/json; charset=utf-8'
  $bytes = [Text.Encoding]::UTF8.GetBytes(($obj | ConvertTo-Json -Compress))
  $res.ContentLength64 = $bytes.Length
  $res.OutputStream.Write($bytes, 0, $bytes.Length)
}

# Limpia un campo para guardarlo en CSV: recorta, quita saltos de línea,
# escapa comillas y neutraliza fórmulas de Excel (=, +, -, @).
function Format-CsvField([string]$value, [int]$max) {
  if ($null -eq $value) { $value = '' }
  $v = ($value -replace '[\r\n\t]+', ' ').Trim()
  if ($v.Length -gt $max) { $v = $v.Substring(0, $max) }
  if ($v -match '^[=+\-@]') { $v = "'" + $v }
  return '"' + $v.Replace('"', '""') + '"'
}

function Send-Presupuesto($ctx) {
  $req = $ctx.Request; $res = $ctx.Response
  if ($req.HttpMethod -ne 'POST') { Write-Json $res 405 @{ ok = $false; error = 'Método no permitido' }; return }
  if ($req.ContentLength64 -gt 20000) { Write-Json $res 413 @{ ok = $false; error = 'Solicitud demasiado grande' }; return }

  $reader = New-Object IO.StreamReader($req.InputStream, [Text.Encoding]::UTF8)
  $raw = $reader.ReadToEnd(); $reader.Close()
  try { $data = $raw | ConvertFrom-Json } catch { Write-Json $res 400 @{ ok = $false; error = 'Datos no válidos' }; return }

  $nombre = "$($data.nombre)".Trim(); $contacto = "$($data.contacto)".Trim()
  if (-not $nombre -or -not $contacto) {
    Write-Json $res 422 @{ ok = $false; error = 'Indica tu nombre y un teléfono o email.' }; return
  }

  if (-not (Test-Path $csvPath)) {
    [IO.File]::WriteAllText($csvPath, "fecha;nombre;contacto;tipo_espacio;necesidad;mensaje`r`n", (New-Object Text.UTF8Encoding($true)))
  }
  $line = @(
    (Format-CsvField (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') 20),
    (Format-CsvField $nombre 100),
    (Format-CsvField $contacto 150),
    (Format-CsvField "$($data.tipo_espacio)" 60),
    (Format-CsvField "$($data.necesidad)" 60),
    (Format-CsvField "$($data.mensaje)" 2000)
  ) -join ';'
  [IO.File]::AppendAllText($csvPath, "$line`r`n", [Text.Encoding]::UTF8)
  Write-Json $res 200 @{ ok = $true }
}

try {
  while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    $path = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath).TrimStart('/')
    if ([string]::IsNullOrEmpty($path)) { $path = 'index.html' }
    $file = [IO.Path]::GetFullPath((Join-Path $root $path))
    $res = $ctx.Response
    try {
      if ($path -eq 'api/presupuesto') {
        Send-Presupuesto $ctx
        Write-Host "$($ctx.Request.HttpMethod) /$path -> $($res.StatusCode)"
        continue
      }
      $blocked = $path -match '(^|/)\.' -or [IO.Path]::GetExtension($file).ToLower() -in @('.csv', '.ps1')
      if (-not $blocked -and $file.StartsWith($root) -and (Test-Path $file -PathType Leaf)) {
        [byte[]]$bytes = [IO.File]::ReadAllBytes($file)
        $ext = [IO.Path]::GetExtension($file).ToLower()
        $res.ContentType = if ($types.ContainsKey($ext)) { $types[$ext] } else { 'application/octet-stream' }
        $res.Headers.Add('Cache-Control', 'no-cache')
        $res.ContentLength64 = $bytes.Length
        if ($ctx.Request.HttpMethod -ne 'HEAD') { $res.OutputStream.Write($bytes, 0, $bytes.Length) }
      } else {
        $res.StatusCode = 404
      }
      Write-Host "$($ctx.Request.HttpMethod) /$path -> $($res.StatusCode)"
    } catch {
      Write-Host "Error en /$path : $($_.Exception.Message)"
    } finally {
      try { $res.Close() } catch {}
    }
  }
} finally {
  $listener.Stop()
}
