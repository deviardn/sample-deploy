# DIBANGKITKAN dari deploy/deploy.yaml oleh bidics-deploykit - jangan ubah manual (ubah deploy.yaml lalu jalankan `deploykit render`).
<#
 sample-deploy (aplikasi latihan deploy) - penerapan manual dengan Docker Compose (Windows).
   .\install.ps1 [up|status|logs|down]
   $env:COMPOSE_OVERRIDES = ""; .\install.ps1 up    (menambah docker-compose.<nama>.yml)
#>
param([ValidateSet('up','status','logs','down')][string]$Action = 'up')
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..\compose')
$Required = 'POSTGRES_PASSWORD'.Split(' ', [StringSplitOptions]::RemoveEmptyEntries)
$NeedFiles = ''.Split(' ', [StringSplitOptions]::RemoveEmptyEntries)
$Networks = ''.Split(' ', [StringSplitOptions]::RemoveEmptyEntries)
$Note = 'Buka http://127.0.0.1:8090 setelah install. Data tersimpan di volume dbdata.'
function Die($m) { Write-Host "GAGAL: $m" -ForegroundColor Red; exit 1 }
function Ok($m) { Write-Host "OK   $m" -ForegroundColor Green }
if ($Note) { Write-Host "Catatan: $Note" }

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { Die 'docker tidak ditemukan' }
docker compose version *> $null; if ($LASTEXITCODE -ne 0) { Die "plugin 'docker compose' v2 tidak ada" }
docker info *> $null; if ($LASTEXITCODE -ne 0) { Die 'daemon Docker tidak berjalan / tidak ada izin' }
Ok 'Docker dan Compose tersedia'

$files = @('-f', 'docker-compose.yml')
foreach ($o in ($env:COMPOSE_OVERRIDES -split '\s+' | Where-Object { $_ })) {
  if (-not (Test-Path "docker-compose.$o.yml")) { Die "docker-compose.$o.yml tidak ada" }
  $files += @('-f', "docker-compose.$o.yml")
}
function DC { docker compose @files @args }

switch ($Action) {
  'up' {
    if (-not (Test-Path .env)) { Die '.env belum ada: salin .env.example menjadi .env lalu isi nilainya' }
    $envText = Get-Content .env
    foreach ($k in $Required) {
      $line = $envText | Where-Object { $_ -match "^$k=(.+)$" } | Select-Object -Last 1
      if (-not $line -and -not [Environment]::GetEnvironmentVariable($k)) { Die "variabel wajib $k belum diisi di .env" }
    }
    foreach ($f in $NeedFiles) { if (-not (Test-Path $f)) { Die "berkas wajib $f tidak ada (lihat deploy/README.md)" } }
    $ovr = @($env:COMPOSE_OVERRIDES -split '\s+' | Where-Object { $_ })
    foreach ($e in $Networks) {
      $o, $n = $e.Split(':', 2)
      if (-not $o -or $ovr -contains $o) { docker network inspect $n *> $null; if ($LASTEXITCODE -ne 0) { Die "jaringan Docker eksternal '$n' belum ada" } }
    }
    Ok 'Prasyarat konfigurasi terpenuhi'
    DC config -q; if ($LASTEXITCODE -ne 0) { Die 'docker compose config tidak valid' }
    DC up -d --build --wait --wait-timeout 600
    if ($LASTEXITCODE -ne 0) { DC ps; Die 'ada service yang tidak sehat (lihat: .\install.ps1 logs)' }
    DC ps
    Ok 'Semua service berjalan dan sehat'
  }
  'status' { DC ps }
  'logs' { DC logs --tail=200 -f }
  'down' { DC down }
}
