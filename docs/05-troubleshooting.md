# Troubleshooting & Gotchas

Kumpulan jebakan nyata yang muncul saat menjalankan Mi Max 2 (oxygen) sebagai server postmarketOS headless, beserta perbaikannya.

---

## Jam balik ke 1970 tiap reboot → TLS gagal

HP ini **tidak punya RTC persisten**, jadi tiap reboot jam kembali ke epoch (1970). Akibatnya koneksi TLS gagal dengan error semacam `certificate is not yet valid`.

**Fix:** set jam sekali secara manual (UTC), lalu pasang chrony agar auto-sync tiap boot:

```sh
sudo date -u -s "<UTC>"          # mis. "2026-06-14 03:00:00"
sudo apk add chrony
sudo rc-update add chronyd default
sudo rc-service chronyd start
```

Set timezone persisten juga (mis. Asia/Jakarta):

```sh
sudo setup-timezone -z Asia/Jakarta
```

---

## Tidak bisa masuk fastboot lewat perintah

> lk2nd **MENGABAIKAN** `reboot bootloader` / RESTART2 — perintah software tidak akan membawamu ke fastboot.

**Fix (cara fisik):** matikan HP sepenuhnya, lalu **tahan Vol(−) + Power** bersamaan untuk masuk ke **stock fastboot**.

---

## Python 3.14 (pmOS edge) + musl: banyak wheel tak ada

pmOS edge memakai Python 3.14, dan banyak paket Python belum menyediakan wheel untuk `cp314` di atas **musl**, sehingga `pip install` gagal build.

**Fix:** pakai `uv` dengan CPython standalone 3.13 (build musl), lalu buat venv di atasnya:

```sh
sudo apk add uv
uv python install 3.13        # CPython musl standalone
uv venv --python 3.13 <path>  # mis. ~/app/.venv
```

---

## Build paket native musl (mis. brotlicffi) gagal

Beberapa paket Python perlu di-compile dari C. Pasang toolchain dan paksa compiler **clang**:

```sh
sudo apk add build-base libffi-dev clang compiler-rt
export CC=clang
```

> **Kenapa clang?** CPython standalone (dari `uv`) di-build dengan clang dan menambahkan flag `--rtlib=compiler-rt`, yang **ditolak gcc**. Memakai `CC=clang` (plus paket `compiler-rt`) menghindari konflik ini.

---

## Reflash userdata → host key SSH baru + `authorized_keys` & NOPASSWD hilang

Setiap kali partisi userdata diflash ulang, rootfs diganti baru sehingga:

- **Host key SSH berubah** → SSH menolak konek. Hapus entri lama di Mac:
  ```sh
  ssh-keygen -R 172.16.42.1
  ```
- **`authorized_keys` hilang** → salin ulang public key:
  ```sh
  ssh-copy-id user@172.16.42.1
  ```
- **NOPASSWD sudo hilang** → tulis ulang `/etc/sudoers.d/010-nopasswd-user`.

---

## Error `/bin/sh: builtin: not found`

Muncul pada app yang menyuntikkan "source bashrc" padahal shell default adalah **busybox sh** (bukan bash).

**Fix:** matikan opsi auto-source-bashrc pada app tersebut, **atau** pasang bash dan jadikan default shell:

```sh
sudo apk add bash
export SHELL=/bin/bash
```

---

## ⚠️ JANGAN `apk upgrade`

OS ini adalah **Alpine edge + testing** (rolling release). Menjalankan `apk upgrade` bisa **merusak WiFi, kernel, atau boot** karena paket bergerak terus di edge.

- **Tidak ada auto-upgrade** — sistem **aman secara default** dan tidak akan meng-upgrade sendiri.
- **Pin** versi yang sudah jalan dan **jangan diutak-atik**. Kalau benar-benar perlu paket baru, install paket spesifik secara hati-hati, bukan `apk upgrade` menyeluruh.

---

## Service lambat bind (~15s di SD625)

Pada SoC SD625, sebagian service (mis. server Node) butuh **~15 detik** untuk benar-benar bind ke port setelah start.

**Fix:** **jangan** cek endpoint langsung setelah `rc-service ... start` — beri jeda dulu sebelum healthcheck pertama, agar tidak salah dikira gagal dan di-restart percuma. (Lihat `healthcheck_delay` pada [pola service OpenRC](04-services-openrc.md).)
