# DIBANGKITKAN dari deploy/deploy.yaml oleh bidics-deploykit - jangan ubah manual (ubah deploy.yaml lalu jalankan `deploykit render`).
# sample-deploy (aplikasi latihan deploy): deploy ke Docker Swarm. Pakai: ./deploy.ps1 [-Stack nama] [-EnvFile .env] [-Prune] [-DryRun]
param([string]$Stack = 'sample-deploy', [string]$EnvFile = '.env', [switch]$Prune, [switch]$DryRun)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$Req = 'BIDICS_IMAGE POSTGRES_PASSWORD'.Split(' ', [StringSplitOptions]::RemoveEmptyEntries)

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw 'docker tidak ditemukan' }
$ctl = (docker info --format '{{.Swarm.ControlAvailable}}' 2>$null)
if ($ctl -ne 'true') { throw 'Node ini bukan manager Swarm aktif. Jalankan di manager.' }
if (-not (Test-Path $EnvFile)) { throw "$EnvFile tidak ada: salin dari .env.example lalu isi." }
foreach ($line in Get-Content $EnvFile) {
  if ($line -match '^\s*#' -or $line -notmatch '^\s*([A-Za-z_][A-Za-z0-9_]*)=(.*)$') { continue }
  $v = $Matches[2].Trim()
  if ($v.Length -ge 2 -and (($v[0] -eq '"' -and $v[-1] -eq '"') -or ($v[0] -eq "'" -and $v[-1] -eq "'"))) { $v = $v.Substring(1, $v.Length - 2) }
  [Environment]::SetEnvironmentVariable($Matches[1], $v, 'Process')
}
$miss = @($Req | Where-Object { -not [Environment]::GetEnvironmentVariable($_, 'Process') })
if ($miss.Count) { throw ("Variabel wajib kosong: " + ($miss -join ', ')) }

docker compose version *> $null
if ($LASTEXITCODE -eq 0) {
  docker compose -f stack.yml config -q
  if ($LASTEXITCODE -ne 0) { throw 'stack.yml tidak valid' }
}
if ($DryRun) { Write-Host 'DryRun: validasi selesai, tidak deploy.'; exit 0 }
$args2 = @('stack', 'deploy', '--with-registry-auth')
if ($Prune) { $args2 += '--prune' }
$args2 += @('-c', 'stack.yml', $Stack)
docker @args2
if ($LASTEXITCODE -ne 0) { throw 'docker stack deploy gagal' }
Write-Host "Selesai. Pantau: docker stack services $Stack"
