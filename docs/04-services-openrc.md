# Pola Service OpenRC yang Andal

Tujuan halaman ini: membuat service (mis. web server, bot, atau router AI) berjalan **24/7** dan **self-heal** di postmarketOS (Alpine/OpenRC). Pola di sini berasal dari deploy nyata di HP headless yang harus tetap hidup tanpa pengawasan.

---

## 1. Pola supervised (auto-restart)

Pakai `supervisor="supervise-daemon"` di file init.d agar OpenRC mengawasi proses dan otomatis me-restart kalau mati. Template lengkap ada di [`scripts/openrc/service-template`](../scripts/openrc/service-template).

```sh
sudo cp scripts/openrc/service-template /etc/init.d/myservice
sudo $EDITOR /etc/init.d/myservice     # ganti placeholder <...> sesuai app-mu
sudo chmod +x /etc/init.d/myservice
sudo rc-update add myservice default
sudo rc-service myservice start
```

> **Gotcha — `command_background=yes` bisa gagal.** Untuk sebagian app, `command_background=yes` menghasilkan error "failed to start" (mis. app yang mengelola fork-nya sendiri secara aneh). Solusinya: **jalankan command di foreground** di bawah `supervise-daemon` — biarkan supervise-daemon yang menangani backgrounding. Hapus `command_background=yes` dan biarkan prosesnya foreground.

---

## 2. Self-heal tak-pernah-nyerah

> **Gotcha.** OpenRC default **menyerah** me-restart sebuah service setelah beberapa kali gagal beruntun. Untuk server yang harus benar-benar tidak pernah berhenti dicoba, naikkan batas respawn jadi tak terbatas.

Backup `rc.conf` lebih dulu, lalu set `respawn_max=0`:

```sh
sudo cp /etc/rc.conf /etc/rc.conf.bak
echo 'respawn_max=0' | sudo tee -a /etc/rc.conf
```

`respawn_max=0` membuat `supervise-daemon` respawn **tanpa batas** — tidak pernah menyerah.

---

## 3. Healthcheck (proses hidup tapi nge-hang)

`supervise-daemon` hanya melacak proses utama, bukan kondisi "sehat"-nya. Untuk app yang bisa **hidup tapi nge-hang** (listener tidak merespons), tambahkan healthcheck periodik di init.d — contoh `wget` ke endpoint app tiap ~30 detik dan restart kalau gagal:

```sh
healthcheck_timer=30
healthcheck_delay=60
healthcheck() {
    wget -qO- --timeout=8 http://127.0.0.1:<port>/<endpoint-sehat> >/dev/null 2>&1
}
```

---

## 4. Watchdog jaringan (lapisan kedua)

Sebagai jaring pengaman terpisah, [`scripts/periodic/net-watchdog`](../scripts/periodic/net-watchdog) memastikan NetworkManager dan Tailscale tetap hidup. Pasang ke direktori periodic 15 menit:

```sh
sudo install -m 0755 scripts/periodic/net-watchdog /etc/periodic/15min/net-watchdog
```

> **WAJIB aktifkan cron.** `crond` **MATI secara default** di postmarketOS. **Tanpa langkah ini, watchdog tidak akan pernah jalan:**
>
> ```sh
> sudo rc-update add crond default
> sudo rc-service crond start
> ```

---

## 5. Bind ke `127.0.0.1`, bukan `0.0.0.0`

Untuk service yang hanya diakses secara lokal atau lewat tailnet, **bind ke `127.0.0.1`** (loopback), **bukan `0.0.0.0`**. Tailscale tetap bisa menjangkaunya lewat alamat tailnet/proxy lokal, sementara service tidak terekspos ke seluruh LAN/WiFi — mengurangi paparan serangan.

Lanjut ke [troubleshooting & gotchas](05-troubleshooting.md).
