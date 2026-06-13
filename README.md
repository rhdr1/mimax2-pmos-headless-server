# Mi Max 2 (oxygen) → Headless postmarketOS Server

Menjadikan **Xiaomi Mi Max 2** (codename **oxygen**, SoC **msm8953/Snapdragon 625**, **4 GB RAM**) sebagai **server headless 24/7** dengan **postmarketOS mainline** (Alpine Linux + OpenRC, **tanpa layar/UI**). HP bekas yang biasanya mubazir disulap jadi mesin Linux ARM hemat daya yang selalu menyala, di-SSH dari mana saja lewat tailnet.

---

## Untuk siapa

Pemilik **Mi Max 2** atau perangkat **msm8953** lain yang ingin punya **server hemat daya** dari HP lama. Banyak pola di repo ini — pola service OpenRC, charge-limiter, dan kumpulan gotchas — **berlaku juga untuk perangkat msm8953 mainline lain**, bukan cuma oxygen.

---

## ⚠️ Reality-check (baca dulu)

**Ini BUKAN port ROM baru.** Perlu ditegaskan dengan jujur: oxygen **sudah** menjadi perangkat **mainline yang dipelihara upstream**. Semua fondasinya sudah ada di hulu:

- **DTS** — `msm8953-xiaomi-oxygen.dts`
- **Kernel** — `linux-postmarketos-qcom-msm8953`
- **Firmware** — `firmware-qcom-msm8953`
- **Device port** — `device-qcom-msm8953`

Yang **dibagikan repo ini** adalah **pengetahuan setup headless-server + script orisinal**, bukan port:

- **Charge-limiter best-effort** untuk msm8953 mainline (ICL-throttle).
- **Pola service OpenRC yang andal** (supervised + self-heal 24/7).
- **Kumpulan gotchas** nyata beserta perbaikannya.

Kalau kamu mencari port ROM, ini bukan tempatnya — pekerjaan berat itu sudah dilakukan komunitas mainline. Repo ini melengkapi dengan "cara menjadikannya server".

---

## Peta isi

**Dokumentasi** (di `docs/`):

- [`docs/01-instalasi.md`](docs/01-instalasi.md) — build image di Mac (lima + pmbootstrap) lalu flash via fastboot.
- [`docs/02-jaringan.md`](docs/02-jaringan.md) — WiFi, NetworkManager, fix DNS, dan Tailscale untuk akses standalone.
- [`docs/03-charge-limiter.md`](docs/03-charge-limiter.md) — membatasi charging best-effort agar baterai tak dipin 100% terus. ⭐
- [`docs/04-services-openrc.md`](docs/04-services-openrc.md) — pola service OpenRC supervised + self-heal 24/7.
- [`docs/05-troubleshooting.md`](docs/05-troubleshooting.md) — jam 1970/TLS, fastboot, Python musl, dan gotchas lain.

**Script** (di `scripts/`):

- `scripts/battery-limiter.sh` — daemon charge-limiter (ICL-throttle, polling SoC).
- `scripts/openrc/battery-limiter` — service OpenRC untuk daemon charge-limiter.
- `scripts/openrc/service-template` — template init.d supervised + self-heal yang siap di-adaptasi.
- `scripts/periodic/net-watchdog` — watchdog 15-menit penjaga NetworkManager & Tailscale.
- `scripts/networkmanager/99-unmanaged.conf` — tandai `usb0`/`rndis0` unmanaged (jaga lifeline SSH-USB).
- `scripts/networkmanager/90-dns-none.conf` — suruh NM tidak mengelola DNS (dipakai bareng resolv.conf statik).

---

## Kredit upstream

Repo ini berdiri di atas kerja keras komunitas mainline:

- Kernel msm8953 mainline — <https://github.com/msm8953-mainline/linux>
- postmarketOS / pmaports — <https://postmarketos.org> · <https://gitlab.postmarketos.org/postmarketOS/pmaports>
- Firmware oxygen — <https://github.com/KnoyanMitsu/firmware-xiaomi-oxygen>

---

## Firmware

Firmware **TIDAK disertakan** di repo ini (proprietary). Ia diambil otomatis dari paket upstream **`firmware-qcom-msm8953`** saat build pmbootstrap.

---

## ⚠️ Disclaimer

**Unofficial. No warranty.** Proses flashing bisa **nge-brick perangkat** dan **menghapus seluruh data** HP. **Backup dulu** sebelum mulai. Semua dilakukan dengan **risiko ditanggung sendiri** — penulis tidak bertanggung jawab atas kerusakan apa pun.

---

## Lisensi

MIT — lihat [`LICENSE`](LICENSE).
