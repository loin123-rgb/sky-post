param(
  [int]$Port = 8765,
  [switch]$NoOpen
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $PSScriptRoot).Path
$rootPrefix = if ($root.EndsWith([IO.Path]::DirectorySeparatorChar)) { $root } else { $root + [IO.Path]::DirectorySeparatorChar }

$mimeMap = @{
  '.html' = 'text/html; charset=utf-8'
  '.js'   = 'application/javascript; charset=utf-8'
  '.css'  = 'text/css; charset=utf-8'
  '.json' = 'application/json; charset=utf-8'
  '.png'  = 'image/png'
  '.jpg'  = 'image/jpeg'
  '.jpeg' = 'image/jpeg'
  '.webp' = 'image/webp'
  '.svg'  = 'image/svg+xml'
  '.ico'  = 'image/x-icon'
  '.mp4'  = 'video/mp4'
  '.webm' = 'video/webm'
  '.mp3'  = 'audio/mpeg'
  '.ogg'  = 'audio/ogg'
  '.wav'  = 'audio/wav'
}

$listener = New-Object System.Net.HttpListener
$url = "http://127.0.0.1:$Port/"
$listener.Prefixes.Add($url)
$listener.Start()

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  SKY POST DX Local Server Running!" -ForegroundColor Yellow
Write-Host "  URL: http://localhost:$Port" -ForegroundColor Green
Write-Host "  Close this window or press Ctrl+C to stop." -ForegroundColor Gray
Write-Host "==========================================" -ForegroundColor Cyan

if (-not $NoOpen) {
  Start-Process "http://localhost:$Port"
}

try {
  while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    $req = $ctx.Request
    $res = $ctx.Response
    try {
      $rawPath = [Uri]::UnescapeDataString($req.Url.AbsolutePath)
      $rel = if ($rawPath -eq '/' -or [string]::IsNullOrWhiteSpace($rawPath)) { 'index.html' } else { $rawPath.TrimStart('/') }
      $target = [IO.Path]::GetFullPath((Join-Path $root $rel))
      if ($target -ne $root -and -not $target.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        $res.StatusCode = 403
        $res.Close()
        continue
      }
      if (-not (Test-Path -LiteralPath $target -PathType Leaf)) {
        $res.StatusCode = 404
        $res.Close()
        continue
      }
      $ext = [IO.Path]::GetExtension($target).ToLowerInvariant()
      $res.ContentType = if ($mimeMap.ContainsKey($ext)) { $mimeMap[$ext] } else { 'application/octet-stream' }
      $res.Headers.Add('Accept-Ranges', 'bytes')
      $res.Headers.Add('Cache-Control', 'no-cache')

      $fi = Get-Item -LiteralPath $target
      $total = $fi.Length
      $rangeHeader = $req.Headers['Range']
      $fs = [IO.File]::Open($target, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
      try {
        if ($rangeHeader -and $rangeHeader -match 'bytes=(\d*)-(\d*)') {
          $start = if ($Matches[1]) { [long]$Matches[1] } else { 0L }
          $end = if ($Matches[2]) { [Math]::Min([long]$Matches[2], $total - 1) } else { $total - 1 }
          if ($start -gt $end -or $start -ge $total) {
            $res.StatusCode = 416
            $res.Headers.Add('Content-Range', "bytes */$total")
            $res.Close()
            continue
          }
          $len = ($end - $start) + 1
          $res.StatusCode = 206
          $res.Headers.Add('Content-Range', "bytes $start-$end/$total")
          $res.ContentLength64 = $len
          $fs.Position = $start
          $buf = New-Object byte[] 65536
          $rem = $len
          while ($rem -gt 0) {
            $n = $fs.Read($buf, 0, [int][Math]::Min($buf.Length, $rem))
            if ($n -le 0) { break }
            $res.OutputStream.Write($buf, 0, $n)
            $rem -= $n
          }
        } else {
          $res.StatusCode = 200
          $res.ContentLength64 = $total
          $fs.CopyTo($res.OutputStream)
        }
      } finally {
        $fs.Dispose()
      }
      $res.OutputStream.Flush()
      $res.Close()
    } catch {
      try { $res.Abort() } catch {}
    }
  }
} finally {
  $listener.Stop()
  $listener.Close()
}
