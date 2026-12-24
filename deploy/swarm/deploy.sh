#!/usr/bin/env sh
# DIBANGKITKAN dari deploy/deploy.yaml oleh bidics-deploykit - jangan ubah manual (ubah deploy.yaml lalu jalankan `deploykit render`).
# sample-deploy (aplikasi latihan deploy): deploy ke Docker Swarm. Pakai: ./deploy.sh [nama-stack]   (env: ENV_FILE=.env, PRUNE=1, DRY_RUN=1)
set -eu
cd "$(dirname "$0")"
STACK="${1:-sample-deploy}"
ENV_FILE="${ENV_FILE:-.env}"
REQ="BIDICS_IMAGE POSTGRES_PASSWORD"

command -v docker >/dev/null 2>&1 || { echo "docker tidak ditemukan" >&2; exit 1; }
if [ "$(docker info --format '{{.Swarm.ControlAvailable}}' 2>/dev/null || true)" != "true" ]; then
  echo "Node ini bukan manager Swarm aktif. Jalankan di manager (docker swarm init / join sudah dilakukan)." >&2
  exit 1
fi
[ -f "$ENV_FILE" ] || { echo "$ENV_FILE tidak ada: salin dari .env.example lalu isi." >&2; exit 1; }
set -a; . "./$ENV_FILE"; set +a

miss=0
for v in $REQ; do
  eval "val=\${$v:-}"
  if [ -z "$val" ]; then echo "Variabel wajib kosong: $v ($ENV_FILE)" >&2; miss=1; fi
done
[ "$miss" -eq 0 ] || exit 1

if docker compose version >/dev/null 2>&1; then
  docker compose -f stack.yml config -q || { echo "stack.yml tidak valid" >&2; exit 1; }
fi
[ "${DRY_RUN:-}" = "1" ] && { echo "DRY_RUN: validasi selesai, tidak deploy."; exit 0; }

PRUNE_FLAG=""
[ "${PRUNE:-}" = "1" ] && PRUNE_FLAG="--prune"
docker stack deploy --with-registry-auth $PRUNE_FLAG -c stack.yml "$STACK"
echo "Selesai. Pantau: docker stack services $STACK"
