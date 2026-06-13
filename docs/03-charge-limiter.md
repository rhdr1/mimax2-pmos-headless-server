# Charge Limiter (best-effort, mainline) ⭐

HP yang dijadikan server **selalu dicolok 24/7**. Membiarkan baterai Li-ion ditahan di 100% terus-menerus mempercepat degradasinya. Halaman ini menjelaskan cara **membatasi charging best-effort** pada msm8953 mainline — lengkap dengan keterbatasannya, yang ditulis jujur.

Ini bagian paling orisinal dari repo. Baca sampai habis, termasuk bagian **Batasan**, sebelum berharap terlalu banyak.

---

## Masalah: tidak ada charge-stop hardware di mainline

Kernel msm8953 mainline **TIDAK menyediakan charge-stop hardware**. Tidak ada knob standar seperti yang dimiliki banyak laptop/ponsel lain. Hasil investigasi langsung di sysfs:

- Node **`qcom-battery`**: semua atribut **read-only** — tidak ada `charge_control_threshold`, tidak ada `charging_enabled`, tidak ada `input_suspend`.
- Node **`qcom-smbchg-usb`**:
  - `online=0` → **diabaikan** (charging tetap jalan).
  - `constant_charge_current=0` → **ditolak** driver.
  - `input_current_limit=0` → **ditolak** driver.

Singkatnya, cara-cara "matikan charging" yang lazim semuanya buntu.

---

## Temuan kunci: satu-satunya lever yang menerima nilai

`input_current_limit` (ICL) **menerima nilai ≥ `100000`**, yaitu **100 mA** — batas minimum yang diizinkan driver. Inilah satu-satunya celah untuk membatasi laju charging: kita tidak bisa menyetop charging, tapi kita bisa **mencekiknya (starve)** sampai 100 mA.

---

## Mekanisme daemon

Script [`scripts/battery-limiter.sh`](../scripts/battery-limiter.sh) melakukan polling SoC tiap 30 detik dan menerapkan histeresis:

- **SoC ≥ `CAP_HI`** (default **90**) → set ICL = `100000` (**100 mA**, *starve*). Dengan asupan hanya 100 mA, beban HP justru lebih besar daripada yang masuk, sehingga HP **memakan baterai** dan SoC turun.
- **SoC ≤ `CAP_LO`** (default **85**) → set ICL = `1000000` (**1 A**, *resume*). Nilai ini **teruji aman** — server tidak mati dan charging normal kembali.
- **Di antara `CAP_LO` dan `CAP_HI`**: ICL dibiarkan apa adanya (zona histeresis), supaya tidak bolak-balik tiap detik.

Log ditulis ke `/var/log/battery-limiter.log`.

---

## Bukti teruji

Pada **SoC 99%**, set `input_current_limit=100000` (100 mA) membuat status baterai berubah menjadi:

```
Discharging (-142mA)
```

walaupun **kabel charger tetap terpasang**. Artinya HP benar-benar menarik daya dari baterai meski sedang dicolok — persis efek yang diinginkan untuk menurunkan SoC dari band atas.

---

## ⚠️ Batasan (baca dengan jujur)

Ini **best-effort**, **BUKAN charge-stop sejati**. Beberapa hal yang harus kamu sadari:

- **Efektivitas band tergantung besar draw vs 100 mA.** Mekanisme ini mengandalkan beban HP yang lebih besar dari 100 mA asupan agar SoC turun.
- **Kalau draw near-idle < 100 mA**, SoC bisa **"nyangkut" di sekitar 90–93%** alih-alih turun sampai 85%, karena asupan 100 mA cukup untuk menutupi beban kecil.
- Meski begitu, kondisi ini **tetap jauh lebih sehat** untuk baterai dibanding dibiarkan **dipin 100% terus-menerus 24/7**.
- Perilaku **holding penuh lintas-jam** (apakah benar-benar stabil bertahan di band atas berjam-jam) **belum diobservasi tuntas**. Anggap ini mitigasi, bukan jaminan.

---

## Cara pasang

1. **Cari node smbchg dulu** — path bisa berbeda antar device:

   ```sh
   grep . /sys/class/power_supply/*/input_current_limit 2>/dev/null
   ```

   Sesuaikan variabel `U=` di dalam `battery-limiter.sh` bila node-nya bukan `qcom-smbchg-usb`.

2. Salin daemon dan beri izin eksekusi:

   ```sh
   sudo cp scripts/battery-limiter.sh /usr/local/bin/battery-limiter.sh
   sudo chmod +x /usr/local/bin/battery-limiter.sh
   ```

3. Pasang service OpenRC:

   ```sh
   sudo cp scripts/openrc/battery-limiter /etc/init.d/battery-limiter
   sudo chmod +x /etc/init.d/battery-limiter
   sudo rc-update add battery-limiter default
   sudo rc-service battery-limiter start
   ```

4. **Atur ambang sesuai selera.** Edit `CAP_HI` dan `CAP_LO` di dalam `/usr/local/bin/battery-limiter.sh` (default 90/85), lalu restart service:

   ```sh
   sudo rc-service battery-limiter restart
   ```

Pantau log untuk memastikan ia bekerja:

```sh
tail -f /var/log/battery-limiter.log
```

Lanjut ke [pola service OpenRC yang andal](04-services-openrc.md).
