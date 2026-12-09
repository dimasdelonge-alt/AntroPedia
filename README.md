# AntroPedia

Aplikasi web minimalis khusus **Status Gizi & Antropometri Pediatrik** untuk Poli Anak & Tim Stunting Rumah Sakit.

## Fitur Utama
- **Login Akun Instansi**: Demo bawaan `rskota` / `antropedia2026` (serta registrasi akun lokal baru).
- **Dashboard Tim Stunting & Filter Kasus**: Ringkasan jumlah pasien **Stunting**, **Wasting / Gizi Buruk**, **BB Kurang**, dan **Normal**, dilengkapi pencarian dan filter instan.
- **Tarik Excel (`.xlsx`) 1 Klik**: Ekspor rekap pasien lengkap dengan Z-score, status Permenkes 2/2020, Waterlow, BBI, TPG, Growth Velocity, dan sheet `Ringkasan_Stunting_Wasting`.
- **Hitung Cepat**: Kalkulator real-time tanpa wajib menyimpan terlebih dulu.
- **Mode Bulky (Kelompok / Massal)**: Unduh template Excel, impor puluhan/ratusan pasien sekaligus, analisis otomatis, simpan & ekspor ulang.
- **Ruang Kerja Pasien**: Input serial 1 halaman + Kurva WHO (`BB/U`, `TB/U`, `BB/TB`, `IMT/U`, `LK/U`) + Kurva CDC 2–20 Thn, TPG & Bone Age.

## Cara Deploy ke GitHub Pages & Custom Domain
1. Buat repository baru di GitHub (mis. `antropedia`).
2. Di folder `D:\antropedia`:
   ```powershell
   git init
   git branch -M main
   git add .
   git commit -m "feat: initial AntroPedia web MVP"
   git remote add origin https://github.com/<username>/antropedia.git
   git push -u origin main
   ```
3. Buka **GitHub Repository -> Settings -> Pages -> Source**, pilih **GitHub Actions**.
4. Workflow `.github/workflows/deploy.yml` akan otomatis build & publish ke GitHub Pages.
5. Jika sudah membeli domain (mis. `antropedia.id`): masukkan domain tersebut di **Settings -> Pages -> Custom domain**, arahkan DNS A record / CNAME ke GitHub Pages, centang **Enforce HTTPS**, lalu jalankan ulang workflow sekali via **Actions -> Deploy AntroPedia to GitHub Pages -> Run workflow**.
   *(Catatan: `--base-href` diatur otomatis oleh `actions/configure-pages@v5` melalui `steps.pages.outputs.base_path`, sehingga bekerja baik di subpath `username.github.io/AntroPedia/` maupun di custom domain `/` tanpa perlu mengedit `.github/workflows/deploy.yml`.)*
