# sample-deploy

Aplikasi CRUD kecil (catatan/to-do) di atas PostgreSQL. **Tujuannya bukan fitur**, tetapi menjadi aplikasi latihan untuk menguji alur deploy ekosistem BIDICS dari awal sampai akhir:

```
laptop  ->  Azure DevOps (git, main)  ->  BIDICS Devops (build, Harbor, deploy dev/stg/prod)  ->  server AWS
```

- API: `GET /health` (hidup), `GET /ready` (database terjangkau), `GET /api/info` (versi + lingkungan), CRUD `/api/items`.
- UI satu halaman di `/` (menampilkan lingkungan dan versi, sehingga terlihat jelas saat rilis berganti).
- Migrasi skema: `python -m app.migrate` (idempoten, mencoba ulang sampai DB siap). Dijalankan sebagai service/Job `migrate` sebelum aplikasi.
- Image non-root (UID 10001, kompatibel OpenShift), konfigurasi hanya lewat environment.

## Menjalankan di laptop

```bash
python -m venv .venv && .venv/Scripts/pip install -r requirements-dev.txt     # Windows; Linux: .venv/bin/pip
# uji terhadap PostgreSQL sungguhan
docker run -d --rm --name pg-uji -e POSTGRES_PASSWORD=dummy -e POSTGRES_DB=sample -p 127.0.0.1:55432:5432 postgres:16-alpine
TEST_DATABASE_URL=postgresql://postgres:dummy@127.0.0.1:55432/sample python -m pytest -q

# jalankan seluruh tumpukan (db + migrate + web) lewat Docker Compose
cd deploy/compose && cp .env.example .env     # isi POSTGRES_PASSWORD
docker compose up -d --build --wait           # http://127.0.0.1:8090
```

Skenario deploy lain (semuanya dibangkitkan dari satu berkas `deploy/deploy.yaml`, jangan ubah hasil bangkitan manual):

| Skenario | Lokasi |
|---|---|
| Docker Compose | `deploy/compose/` |
| Kubernetes (k3s, RKE2, OpenShift, generic x dev/stg/prod) | `deploy/k8s/overlays/<distro>-<env>` (`kubectl apply -k ...`) |
| Manual (skrip) | `deploy/manual/install.sh`, `install.ps1`, `install.bat` |

Ubah pengaturan di `deploy/deploy.yaml`, lalu `python <bidics-dev-infra>/tools/deploykit/deploykit.py render` dan `... check`.

## Rencana alur: laptop -> Devops -> AWS

Setiap tahap punya gerbang lulus; tahap berikutnya tidak dimulai sebelum gerbang lulus.

| Tahap | Isi | Gerbang lulus |
|---|---|---|
| 1. Laptop | pytest lulus, `docker compose up` jalan, `/ready` 200, CRUD jalan | **Sudah lulus** (lihat bawah) |
| 2. Git | repo `sample-deploy` dibuat di Azure DevOps, `git push origin main` | cabang `main` ada di remote |
| 3. Devops | daftarkan project `sample-deploy` (repo SCM, registry Harbor, environment dev/stg/prod, variabel `POSTGRES_PASSWORD` sebagai rahasia per environment) | project muncul, pipeline terdaftar |
| 4. Build | Devops membangun image dari `Dockerfile`, memberi tag SHA 8 karakter, mendorong ke Harbor/ECR | build sukses, image ada di registry |
| 5. Deploy dev di AWS | Devops SSH ke EC2, menulis `.env` (tanpa rahasia di repo), `docker compose pull && up -d` | `http://<host>/ready` 200, UI menampilkan `dev` + tag |
| 6. Promosi | stg lalu prod lewat tombol promosi (prod: persetujuan orang kedua) | UI menampilkan `stg`/`prod` + tag |
| 7. Uji gagal | ubah kode, build gagal / rollback ke tag sebelumnya | rollback mengembalikan versi lama |

Prasyarat tahap 2 ke atas (menunggu Anda): repo remote di Azure DevOps, token SCM untuk Devops, server deploy (EC2) dengan SSH, dan akses AWS (profil CLI `bidics`).

## Hasil uji di laptop (24 Des 2026)

- pytest 3 lulus terhadap PostgreSQL 16 sungguhan.
- `deploykit check` hijau; `kubectl kustomize` sukses untuk 12 overlay.
- `docker compose up --wait`: `migrate` selesai, `web` sehat, POST/GET `/api/items` berhasil, proses berjalan UID 10001.
- Belum diuji: Kubernetes sungguhan, Devops, AWS.
