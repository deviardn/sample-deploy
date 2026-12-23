#!/usr/bin/env bash
# DIBANGKITKAN dari deploy/deploy.yaml oleh bidics-deploykit - jangan ubah manual (ubah deploy.yaml lalu jalankan `deploykit render`).
# sample-deploy (aplikasi latihan deploy) - penerapan manual dengan Docker Compose.
#   ./install.sh [up|status|logs|down]     (bawaan: up)
#   COMPOSE_OVERRIDES="" ./install.sh up    (menambah berkas docker-compose.<nama>.yml)
set -euo pipefail
cd "$(dirname "$0")/../compose"
ACTION="${1:-up}"
REQUIRED='POSTGRES_PASSWORD'
NEEDFILES=''
NETWORKS=''
NOTE='Buka http://127.0.0.1:8090 setelah install. Data tersimpan di volume dbdata.'
red() { printf '\033[31m%s\033[0m\n' "$*" >&2; }
ok()  { printf '\033[32mOK\033[0m   %s\n' "$*"; }
die() { red "GAGAL: $*"; exit 1; }
[ -n "$NOTE" ] && printf 'Catatan: %s\n' "$NOTE"

command -v docker >/dev/null 2>&1 || die "docker tidak ditemukan"
docker compose version >/dev/null 2>&1 || die "plugin 'docker compose' v2 tidak ada"
docker info >/dev/null 2>&1 || die "daemon Docker tidak berjalan / tidak ada izin"
ok "Docker dan Compose tersedia"

FILES=(-f docker-compose.yml)
for o in ${COMPOSE_OVERRIDES:-}; do
  [ -f "docker-compose.$o.yml" ] || die "docker-compose.$o.yml tidak ada"
  FILES+=(-f "docker-compose.$o.yml")
done
dc() { docker compose "${FILES[@]}" "$@"; }

if [ "$ACTION" = "up" ]; then
  [ -f .env ] || die ".env belum ada: salin .env.example menjadi .env lalu isi nilainya"
  for k in $REQUIRED; do
    v="$(grep -E "^${k}=" .env | tail -n1 | cut -d= -f2- || true)"
    [ -n "${v}" ] || [ -n "${!k:-}" ] || die "variabel wajib $k belum diisi di .env"
  done
  for f in $NEEDFILES; do [ -f "$f" ] || die "berkas wajib $f tidak ada (lihat deploy/README.md)"; done
  for e in $NETWORKS; do
    o="${e%%:*}"; n="${e#*:}"
    if [ -z "$o" ] || [[ " ${COMPOSE_OVERRIDES:-} " == *" $o "* ]]; then
      docker network inspect "$n" >/dev/null 2>&1 || die "jaringan Docker eksternal '$n' belum ada"
    fi
  done
  ok "Prasyarat konfigurasi terpenuhi"
  dc config -q || die "docker compose config tidak valid"
  dc pull --ignore-buildable --quiet 2>/dev/null || true
  dc up -d --build --wait --wait-timeout 600 || { dc ps; die "ada service yang tidak sehat (lihat: ./install.sh logs)"; }
  dc ps
  ok "Semua service berjalan dan sehat"
elif [ "$ACTION" = "status" ]; then dc ps
elif [ "$ACTION" = "logs" ]; then dc logs --tail=200 -f
elif [ "$ACTION" = "down" ]; then dc down
else die "perintah tidak dikenal: $ACTION (up|status|logs|down)"; fi
