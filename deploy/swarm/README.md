<!-- DIBANGKITKAN dari deploy/deploy.yaml oleh bidics-deploykit - jangan ubah manual (ubah deploy.yaml lalu jalankan `deploykit render`). -->
# sample-deploy (aplikasi latihan deploy): Docker Swarm

Skenario opsional (opt-in lewat blok `swarm:` di `deploy.yaml`). Cara Compose/Kubernetes/manual tetap berlaku.

## Prasyarat
- Cluster Swarm aktif dan perintah dijalankan di **node manager** (`docker info` -> `Swarm: active`, `Is Manager: true`).
- Image aplikasi ada di registry yang dapat dijangkau **semua node** (Swarm tidak membangun image). Login registry di manager; deploy memakai `--with-registry-auth` agar kredensial diteruskan ke node lain.
- Docker >= 25 bila memakai job migrasi `replicated-job` (bawaan); untuk versi lebih lama set `swarm.migration.mode: oneshot`.
- Komponen **db** memakai volume lokal-node: beri label pada node tempat datanya berada: `docker node update --label-add sample-deploy-db=true <nama-node>` (label/constraint dapat diubah di `swarm.components.db.placement`).

## Deploy manual
```sh
cd deploy/swarm
cp .env.example .env     # atau .env.<env>.example; isi nilai (terutama rahasia dan image)
set -a; . ./.env; set +a
docker stack deploy --with-registry-auth -c stack.yml sample-deploy
```

Atau pakai skrip bantu (memeriksa manager, variabel wajib, lalu deploy): `./deploy.sh [nama-stack]` / `./deploy.ps1 [-Stack nama]`.
Opsi: `ENV_FILE=.env.prod ./deploy.sh`, `PRUNE=1` (hapus service yang tidak ada lagi), `DRY_RUN=1` (hanya validasi).

## Operasi
- Status: `docker stack services sample-deploy` dan `docker service ps sample-deploy_<komponen> --no-trunc`.
- Log: `docker service logs -f sample-deploy_<komponen>`.
- Rollback manual: `docker service rollback sample-deploy_<komponen>` (rollback otomatis aktif bila update gagal: `failure_action: rollback`).
- Hapus: `docker stack rm sample-deploy` (volume bernama tidak ikut terhapus).

## Variabel wajib
`BIDICS_IMAGE`, `POSTGRES_PASSWORD`

## Jebakan Swarm
- `depends_on` diabaikan: urutan start tidak dijamin; andalkan healthcheck dan restart_policy.
- Swarm tidak membaca `.env`; variabel yang kosong tanpa bentuk `${VAR:?}` diam-diam menjadi string kosong.
- Volume bernama bersifat lokal-node; tanpa constraint, task bisa pindah node dan "kehilangan" data.
- Port mode `ingress` memakai routing mesh (alamat bind host tidak didukung); mode `host` mengikat di node tempat task jalan.
- Nilai rahasia berada di environment service (terlihat via `docker service inspect`); Docker secrets belum dibangkitkan.
- Job migrasi tidak ditunggu service lain; web harus tahan skema transisi atau gagal sehat lalu dibatalkan otomatis.
