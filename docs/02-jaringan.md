# Jaringan (WiFi, NetworkManager, DNS, Tailscale)

Image `ui=none` sengaja dibuat **sangat minim** — secara default **tidak ada tool WiFi** sama sekali. Halaman ini menambahkan stack jaringan, menghindari beberapa jebakan yang bisa memutus akses, lalu memasang Tailscale agar HP jadi server standalone yang reachable dari mana saja.

---

## 1. Rebuild image dengan paket jaringan

Tambahkan paket yang dibutuhkan ke konfigurasi build, lalu install ulang dan reflash partisi userdata:

```sh
pmbootstrap config extra_packages "networkmanager,networkmanager-cli,wpa_supplicant,wireless-regdb,tailscale,iw"
pmbootstrap install --password mimax2pmos    # ganti dengan password sendiri
pmbootstrap export
```

Lalu flash ulang **userdata** dari Mac (lk2nd di partisi boot tidak perlu diganti):

```sh
adb reboot bootloader
fastboot flash userdata qcom-msm8953.img
fastboot reboot
```

> **Gotcha — reflash userdata menghapus state.** Karena rootfs diganti baru, beberapa hal hilang dan harus disetel ulang:
> - **Host key SSH baru** → hapus entri lama dari `known_hosts` di Mac (`ssh-keygen -R 172.16.42.1`), jika tidak SSH akan menolak konek.
> - **`authorized_keys` hilang** → salin ulang public key kamu ke HP (`ssh-copy-id user@172.16.42.1`).
> - **NOPASSWD sudo hilang** → tulis ulang `/etc/sudoers.d/010-nopasswd-user`.

---

## 2. Gotcha penting: tandai `usb0` unmanaged SEBELUM start NetworkManager

> **Bisa langsung memutus akses kalau dilewati.** Saat NetworkManager (NM) start, secara default ia akan mengambil alih **semua** interface — termasuk `usb0`, yaitu **lifeline SSH lewat kabel USB** kamu. Begitu NM "mengelola" `usb0`, koneksi SSH bisa putus dan HP jadi tak terjangkau.

Tandai `usb0` (dan `rndis0`) sebagai unmanaged **sebelum** menyalakan NM. Pakai file yang sudah disediakan di repo:

```sh
sudo cp scripts/networkmanager/99-unmanaged.conf /etc/NetworkManager/conf.d/99-unmanaged.conf
```

Isi file tersebut:

```ini
[keyfile]
unmanaged-devices=interface-name:usb0;interface-name:rndis0
```

Baru setelah itu aman menyalakan NetworkManager:

```sh
sudo rc-update add networkmanager default
sudo rc-service networkmanager start
```

---

## 3. Konek ke WiFi

Chip WiFi `wcn36xx` berfungsi pada oxygen di kernel mainline. Konek dengan `nmcli`:

```sh
sudo nmcli dev wifi connect "<SSID>" password "<WIFI_PASSWORD>"
```

Cek statusnya:

```sh
nmcli dev status
ip addr show wlan0
```

---

## 4. Gotcha DNS: stub resolved yang mati

> **Masalah.** `/etc/resolv.conf` default menunjuk ke stub systemd-resolved di `127.0.0.53`. Pada postmarketOS yang memakai **OpenRC** (bukan systemd), stub ini **mati**, sehingga **resolusi DNS gagal total** walau WiFi sudah konek dan punya IP.

**Perbaikan dua langkah:**

a. Suruh NetworkManager **tidak mengelola DNS** sama sekali, supaya ia tidak menimpa `resolv.conf`. Pakai file dari repo:

```sh
sudo cp scripts/networkmanager/90-dns-none.conf /etc/NetworkManager/conf.d/90-dns-none.conf
```

Isi file:

```ini
[main]
dns=none
```

b. Tulis `/etc/resolv.conf` **statik** sendiri, contoh:

```
nameserver 192.168.x.y
nameserver 1.1.1.1
nameserver 8.8.8.8
options timeout:2 attempts:2
```

> Ganti `192.168.x.y` dengan resolver router/LAN-mu (boleh dihapus jika tidak ada). `1.1.1.1` dan `8.8.8.8` adalah fallback publik. Setelah ini, restart NM lalu uji: `nslookup postmarketos.org` atau `ping -c1 1.1.1.1` lalu `ping -c1 postmarketos.org`.

---

## 5. Tailscale: akses dari mana saja, standalone

Daftarkan node ke tailnet dengan hostname yang gampang diingat:

```sh
sudo rc-update add tailscale default
sudo rc-service tailscale start
sudo tailscale up --hostname=hp-oxygen --accept-dns=false
```

`--accept-dns=false` mencegah Tailscale mengutak-atik DNS (kita sudah kelola DNS statik di langkah 4).

> **Gotcha — jangan pakai `--ssh`.** Flag `--ssh` (Tailscale SSH) memunculkan **"additional check" lewat browser setiap kali konek**, yang menyusahkan untuk HP headless. Matikan dan pakai **OpenSSH dengan key-auth biasa** saja:
>
> ```sh
> sudo tailscale set --ssh=false
> ```

**Hasil akhir:** node `hp-oxygen` reachable lewat tailnet di `100.x.y.z` — bahkan setelah **kabel USB dicabut**. HP menjadi **server standalone** yang bisa di-SSH dari mana pun selama terhubung tailnet:

```sh
ssh user@100.x.y.z
```

Lanjut ke [charge limiter](03-charge-limiter.md) agar baterai tidak terus-menerus dipin di 100%.
