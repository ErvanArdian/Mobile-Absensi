# Changelog - Aplikasi Absensi Mobile

## [Update] - 2025-01-18

### ✨ Fitur Baru & Perbaikan

#### 1. **Perubahan Teks Tombol**
- ❌ "Tidak Hadir" → ✅ "Izin Cuti/Sakit"
- Subtitle: "Ajukan izin jika tidak bisa hadir"

#### 2. **Tampilan Tombol Selalu Muncul**
Semua 3 tombol sekarang **selalu ditampilkan**:
- 🟢 Absen Masuk
- 🟠 Absen Keluar  
- 🔴 Izin Cuti/Sakit

Tombol yang tidak bisa diakses akan tampil **redup (opacity 50%)** dan berwarna abu-abu.

#### 3. **Logika Akses Tombol Berdasarkan Status**

##### **Kondisi 1: Belum Absen Masuk**
- ✅ **Absen Masuk**: Bisa diakses
- ❌ **Absen Keluar**: Tidak bisa diakses
  - Notifikasi: "Anda belum melakukan absensi masuk"
- ✅ **Izin Cuti/Sakit**: Bisa diakses

##### **Kondisi 2: Sudah Absen Masuk**
- ❌ **Absen Masuk**: Tidak bisa diakses
  - Notifikasi: "Anda sudah melakukan absensi masuk hari ini"
- ✅ **Absen Keluar**: Bisa diakses
- ❌ **Izin Cuti/Sakit**: Tidak bisa diakses
  - Notifikasi: "Tidak bisa mengajukan izin karena sudah absen masuk"

##### **Kondisi 3: Sudah Absen Keluar**
- ❌ **Absen Masuk**: Tidak bisa diakses
  - Notifikasi: "Anda sudah melakukan absensi masuk hari ini"
- ❌ **Absen Keluar**: Tidak bisa diakses
  - Notifikasi: "Anda sudah melakukan absensi keluar hari ini"
- ❌ **Izin Cuti/Sakit**: Tidak bisa diakses
  - Notifikasi: "Tidak bisa mengajukan izin karena sudah absen masuk"

#### 4. **Hari Libur (Sabtu & Minggu)**
- ❌ **Semua tombol tidak bisa diakses**
- Status text: "Hari ini libur (Sabtu/Minggu)"
- Notifikasi saat klik tombol: "Hari Sabtu/Minggu adalah hari libur"
- Tombol tampil redup dan berwarna abu-abu

#### 5. **Reset Otomatis Setiap Hari**
- Status absensi direset otomatis saat berganti hari
- Sistem cek tanggal hari ini vs tanggal absensi terakhir
- Jika berbeda, status kembali ke "Belum absen masuk"

---

## 🎯 **Alur Penggunaan:**

### **Hari Kerja (Senin - Jumat):**

#### **Pagi Hari (Belum Absen):**
```
Status: "Belum absensi masuk"

Tombol:
✅ Absen Masuk (hijau, aktif)
⚪ Absen Keluar (abu-abu, redup)
✅ Izin Cuti/Sakit (merah, aktif)
```

#### **Setelah Absen Masuk:**
```
Status: "Anda sudah absen masuk jam 08:00"

Tombol:
⚪ Absen Masuk (abu-abu, redup)
✅ Absen Keluar (orange, aktif)
⚪ Izin Cuti/Sakit (abu-abu, redup)
```

#### **Setelah Absen Keluar:**
```
Status: "Anda sudah absen keluar jam 17:00"

Tombol:
⚪ Absen Masuk (abu-abu, redup)
⚪ Absen Keluar (abu-abu, redup)
⚪ Izin Cuti/Sakit (abu-abu, redup)
```

### **Hari Libur (Sabtu - Minggu):**
```
Status: "Hari ini libur (Sabtu/Minggu)"

Tombol:
⚪ Absen Masuk (abu-abu, redup)
⚪ Absen Keluar (abu-abu, redup)
⚪ Izin Cuti/Sakit (abu-abu, redup)

Semua tombol tidak bisa diklik
```

---

## 🔧 **Perubahan Teknis:**

### **File yang Dimodifikasi:**
- `lib/main.dart`

### **Fungsi yang Ditambahkan:**
1. **Deteksi Weekend:**
   ```dart
   final isWeekend = now.weekday == DateTime.saturday || now.weekday == DateTime.sunday;
   ```

2. **Parameter `isEnabled` di `_buildActionButton`:**
   - Mengatur opacity (1.0 atau 0.5)
   - Mengatur warna (normal atau abu-abu)

3. **Validasi di setiap `onTap`:**
   - Cek weekend
   - Cek status absensi
   - Tampilkan notifikasi jika tidak bisa diakses

### **Status Text yang Ditambahkan:**
- "Hari ini libur (Sabtu/Minggu)"
- "Belum absensi masuk"
- "Anda sudah absen masuk jam XX:XX"
- "Anda sudah absen keluar jam XX:XX"

---

## 📱 **Testing Checklist:**

### **Test 1: Hari Kerja - Belum Absen**
- [ ] Tombol "Absen Masuk" aktif (hijau)
- [ ] Tombol "Absen Keluar" redup (abu-abu)
- [ ] Tombol "Izin Cuti/Sakit" aktif (merah)
- [ ] Klik "Absen Keluar" → Notifikasi "belum absen masuk"
- [ ] Klik "Absen Masuk" → Bisa absen

### **Test 2: Hari Kerja - Sudah Absen Masuk**
- [ ] Tombol "Absen Masuk" redup (abu-abu)
- [ ] Tombol "Absen Keluar" aktif (orange)
- [ ] Tombol "Izin Cuti/Sakit" redup (abu-abu)
- [ ] Klik "Absen Masuk" → Notifikasi "sudah absen masuk"
- [ ] Klik "Izin Cuti/Sakit" → Notifikasi "tidak bisa karena sudah absen"
- [ ] Klik "Absen Keluar" → Bisa absen

### **Test 3: Hari Kerja - Sudah Absen Keluar**
- [ ] Semua tombol redup (abu-abu)
- [ ] Klik tombol apapun → Notifikasi sesuai

### **Test 4: Hari Sabtu/Minggu**
- [ ] Status: "Hari ini libur (Sabtu/Minggu)"
- [ ] Semua tombol redup (abu-abu)
- [ ] Klik tombol apapun → Notifikasi "hari libur"

### **Test 5: Reset Harian**
- [ ] Absen hari ini
- [ ] Tunggu sampai besok (atau ubah tanggal sistem)
- [ ] Buka aplikasi → Status kembali "Belum absen masuk"
- [ ] Tombol kembali ke kondisi awal

---

## 🎨 **Visual Changes:**

### **Before:**
- Tombol muncul/hilang berdasarkan kondisi
- Hanya 1-2 tombol terlihat di satu waktu

### **After:**
- Semua 3 tombol selalu terlihat
- Tombol yang tidak aktif tampil redup (opacity 50%)
- Icon dan text berwarna abu-abu saat disabled
- Bar samping berwarna abu-abu saat disabled

---

## 🚀 **Cara Update:**

```bash
cd "c:\mobile\Mobile Absensi"
flutter run
```

Tidak perlu `flutter clean` karena hanya perubahan logic, bukan dependencies.

---

## 📝 **Notes:**

1. **Logika Izin/Cuti:**
   - Hanya bisa diajukan **sebelum** absen masuk
   - Ini mencegah data ganda (sudah hadir tapi juga izin)
   - Sesuai dengan logika bisnis yang benar

2. **Hari Libur:**
   - Sabtu & Minggu otomatis libur
   - Tidak bisa absen atau ajukan izin
   - Untuk libur nasional, perlu tambahan logic (future enhancement)

3. **Reset Harian:**
   - Otomatis berdasarkan perbandingan tanggal
   - Tidak perlu cron job atau background service
   - Cek dilakukan setiap kali buka aplikasi

---

## 🔮 **Future Enhancements:**

- [ ] Tambah konfigurasi hari libur nasional
- [ ] Tambah jam kerja (misal: absen masuk hanya 07:00-09:00)
- [ ] Tambah reminder notifikasi
- [ ] Tambah konfirmasi sebelum submit
- [ ] Tambah history log perubahan status
