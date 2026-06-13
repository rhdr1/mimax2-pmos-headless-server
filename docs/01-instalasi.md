# Instalasi & Flash dari macOS

> ⚠️ **PERINGATAN.** Proses ini **mem-WIPE total** HP (semua data hilang). **Backup dulu** apa pun yang penting. Salah langkah bisa **nge-brick** perangkat. Semua dilakukan dengan **risiko ditanggung sendiri** — tidak ada garansi.

Halaman ini membangun image postmarketOS untuk Mi Max 2 (oxygen, msm8953/SD625) di Mac, lalu mem-flash-nya ke HP.

---

## 1. Build environment di Mac (lima VM)

VM build memakai arsitektur arm64 agar cocok dengan target dan agar pmbootstrap berjalan mulus. Pasang [lima](https://lima-vm.io/):

```sh
brew install lima
```

Buat VM Ubuntu 24.04 arm64 dengan backend `vz` (Virtualization.framework Apple), beri resource secukupnya untuk build (build pmaports cukup berat):

```sh
limactl create --name=pmos \
  --arch=aarch64 --vm-type=vz \
  --cpus=4 --memory=8 --disk=60 \
  template://ubuntu-24.04
limactl start pmos
limactl shell pmos
```

> Catatan: `--cpus=4 --memory=8 --disk=60` (4 CPU / 8 GB RAM / 60 GB disk) adalah contoh nyaman. Build bisa jalan dengan resource lebih kecil, hanya lebih lama.

### Pasang pmbootstrap 3.10.1 dari gitlab.postmarketos.org

> **Penting (gotcha):** rilis pmbootstrap di **PyPI sudah yanked** dan mirror **gitlab.com sudah mati**. Ambil langsung dari instance resmi **gitlab.postmarketos.org**, jangan dari sumber lain.

Di dalam VM:

```sh
sudo apt update && sudo apt install -y git python3
git clone https://gitlab.postmarketos.org/postmarketOS/pmbootstrap.git ~/pmbootstrap
git -C ~/pmbootstrap checkout 3.10.1
mkdir -p ~/.local/bin
ln -sf ~/pmbootstrap/pmbootstrap.py ~/.local/bin/pmbootstrap
export PATH="$HOME/.local/bin:$PATH"
pmbootstrap --version   # harus 3.10.1
```

---

## 2. Inisialisasi pmbootstrap (trik headless)

> **Gotcha:** `pmbootstrap init` **interaktif penuh** — banyak prompt yang menunggu input manual. Untuk pemakaian headless/scriptable, pre-seed config-nya lebih dulu, lalu jawab semua prompt dengan default.

Buat file `~/.config/pmbootstrap_v3.cfg` berisi minimal:

```ini
[pmbootstrap]
device = qcom-msm8953
ui = none
```

Lalu jalankan init dengan semua prompt mengambil nilai default (string kosong → enter):

```sh
yes "" | pmbootstrap init --shallow-initial-clone
```

`--shallow-initial-clone` mempercepat clone awal pmaports.

---

## 3. Port device (pakai port generic, bukan `mido`)

Set device dan UI secara eksplisit:

```sh
pmbootstrap config device qcom-msm8953
pmbootstrap config ui none
```

> **Catatan penting:** gunakan **port generic `device-qcom-msm8953`**, **bukan** device pkg `mido` — yang sudah **ARCHIVED**. Bootloader pengganti **lk2nd otomatis mendeteksi device** dan **memilih DTB oxygen** yang benar saat boot, jadi satu image generic melayani banyak varian msm8953 sekaligus.

---

## 4. Build & export image

Build instalasi (set password login — **ganti `mimax2pmos` dengan password sendiri**):

```sh
pmbootstrap install --password mimax2pmos
pmbootstrap export
```

Hasil export adalah dua file image:

- `lk2nd.img` — bootloader pengganti yang dipasang ke partisi `boot`.
- `qcom-msm8953.img` — root filesystem yang dipasang ke partisi `userdata`.

---

## 5. Flash dari host macOS

> **Kenapa dari Mac, bukan dari VM?** VM lima **tidak passthrough USB**, jadi `adb`/`fastboot` harus dijalankan dari **host macOS**. Salin `lk2nd.img` dan `qcom-msm8953.img` keluar dari VM lebih dulu (mis. lewat folder mount lima atau `scp`).

Pasang tools di Mac bila belum ada:

```sh
brew install android-platform-tools
```

Langkah flash (urut):

1. Reboot HP ke bootloader:
   ```sh
   adb reboot bootloader
   ```
2. **RAM-test dulu** lk2nd sebelum di-flash permanen (boot dari RAM, tidak menulis ke disk):
   ```sh
   fastboot boot lk2nd.img
   ```
   Verifikasi product yang dilaporkan **harus** `lk2nd-msm8953`:
   ```sh
   fastboot getvar product
   ```
3. Kembali ke bootloader:
   ```sh
   fastboot reboot bootloader
   ```
4. Flash lk2nd ke partisi boot:
   ```sh
   fastboot flash boot lk2nd.img
   ```
5. Flash root filesystem ke userdata:
   ```sh
   fastboot flash userdata qcom-msm8953.img
   ```
6. Reboot ke sistem baru:
   ```sh
   fastboot reboot
   ```

---

## 6. Akses awal lewat USB-net

Setelah boot, postmarketOS memunculkan jaringan USB (RNDIS). Penetapan IP-nya tetap:

- Mac (host): `172.16.42.2`
- HP (pmOS): `172.16.42.1`

Login lewat SSH (password adalah yang kamu set di langkah 4 — contoh `mimax2pmos`, **ganti dengan password sendiri**):

```sh
ssh user@172.16.42.1
```

---

## 7. Resize root filesystem

> **Gotcha:** image root fs punya ukuran **tetap (~916 MB)** dan **tidak auto-expand**, sehingga root cepat penuh begitu mulai dipakai.

Perbaiki dengan online resize agar root memakai seluruh ruang yang tersedia (~22 GB). Cari dulu device root yang aktif, lalu resize:

```sh
# Lihat device root yang sedang dipakai
findmnt /
# Online resize (sesuaikan nama device, contoh /dev/loop0p2)
sudo resize2fs /dev/loop0p2
```

> Sesuaikan `/dev/loop0p2` dengan device root sebenarnya pada perangkatmu. `resize2fs` mendukung online resize sehingga tidak perlu unmount.

Selesai. Lanjut ke [jaringan & WiFi](02-jaringan.md).
