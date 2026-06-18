# Absensi Mobile

Aplikasi mobile absensi berbasis Flutter/Dart dengan fitur lengkap untuk manajemen kehadiran karyawan.

## Fitur Utama

### 1. **Autentikasi**
- Login dengan username & password
- Integrasi dengan Supabase

### 2. **Absensi Berbasis Lokasi**
- **Absen Masuk** - Hanya tersedia jika belum absen hari ini
- **Absen Keluar** - Hanya muncul setelah absen masuk
- Integrasi GPS/Geolocator
- Peta interaktif dengan OpenStreetMap
- Input nama tempat dan keterangan

### 3. **Manajemen Izin**
- Izin sakit (untuk hari ini)
- Pengajuan cuti (dengan rentang tanggal)
- Form dengan validasi

### 4. **Riwayat Absensi**
- Kalender bulanan dengan status kehadiran
- Indikator visual:
  - ✓ Hadir (hijau)
  - ✗ Tidak hadir (merah)
  - 📋 Izin/Cuti (orange)
  - 🏖️ Libur Sabtu/Minggu (merah)
- Navigasi antar bulan
- Legend keterangan status

### 5. **Pengaturan**
- Upload foto profil (coming soon)
- Informasi akun
- Ubah password (coming soon)
- Notifikasi (coming soon)
- Logout dengan konfirmasi

### 6. **Dashboard**
- Tampilan jam dan tanggal real-time
- Status absensi terakhir
- Tombol aksi conditional (absen masuk/keluar)
- Profil karyawan

## Struktur Proyek

```
lib/
├── main.dart                    # Entry point & main menu
├── app/
│   ├── attendance_flow.dart     # Absensi masuk/keluar & izin
│   ├── login_flow.dart          # Login screen
│   ├── models.dart              # Data models
│   ├── widgets.dart             # Reusable widgets
│   ├── history_screen.dart      # Halaman riwayat absensi
│   └── settings_screen.dart     # Halaman pengaturan
```

## Database (Supabase)

### Tabel:
1. **employees** - Data karyawan & login
2. **attendance** - Riwayat absensi masuk/keluar
3. **leave_requests** - Pengajuan izin/cuti

Schema SQL lengkap ada di `supabase_schema.sql`

## Cara Menjalankan

### 1. Install Flutter SDK
Download dari [flutter.dev](https://flutter.dev)

### 2. Clone & Install Dependencies
```bash
git clone <repository-url>
cd "Mobile Absensi"
flutter pub get
```

### 3. Setup Supabase
1. Buat project di [supabase.com](https://supabase.com)
2. Jalankan SQL di `supabase_schema.sql` di SQL Editor
3. Copy URL dan Anon Key dari project settings
4. Update di `lib/main.dart`:
```dart
await Supabase.initialize(
  url: 'YOUR_SUPABASE_URL',
  anonKey: 'YOUR_SUPABASE_ANON_KEY',
);
```

### 4. Konfigurasi Izin Lokasi

#### Android (`android/app/src/main/AndroidManifest.xml`):
```xml
<manifest ...>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
    <uses-permission android:name="android.permission.INTERNET" />
    
    <application ...>
        ...
    </application>
</manifest>
```

#### iOS (`ios/Runner/Info.plist`):
```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Aplikasi membutuhkan akses lokasi untuk absensi masuk dan keluar.</string>
<key>NSLocationAlwaysUsageDescription</key>
<string>Aplikasi membutuhkan akses lokasi untuk absensi.</string>
```

### 5. Jalankan Aplikasi
```bash
flutter run
```

## Dependencies

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_localizations:
    sdk: flutter
  cupertino_icons: ^1.0.8
  geolocator: ^13.0.2
  intl: 0.20.2
  supabase_flutter: ^2.12.4
  flutter_map: ^8.3.0
  latlong2: ^0.9.1
```

## Fitur Baru (Update Terbaru)

### ✅ Logika Absensi Conditional
- Tombol "Absen Masuk" hanya muncul jika belum absen hari ini
- Tombol "Absen Keluar" hanya muncul setelah absen masuk
- Tombol "Tidak Hadir" selalu tersedia

### ✅ Halaman Riwayat Absensi
- Kalender bulanan interaktif
- Status kehadiran per tanggal
- Sabtu & Minggu otomatis ditandai libur (merah)
- Integrasi dengan data cuti/izin
- Legend keterangan lengkap

### ✅ Halaman Pengaturan
- Upload foto profil (UI ready, implementasi coming soon)
- Menu pengaturan akun
- Tombol logout dengan konfirmasi
- Informasi aplikasi

### ✅ Bottom Navigation
- Beranda (Dashboard)
- Riwayat (Kalender)
- Pengaturan

### ✅ Hapus Section Pengumuman
- Section pengumuman dihapus dari dashboard
- Fokus pada fitur absensi dan riwayat

## Testing

Login credentials (default dari schema):
- Username: `admin` / Password: `123456`
- Username: `ervan` / Password: `123456`
- Username: `budi` / Password: `123456`

## Roadmap

### Coming Soon:
- [ ] Upload foto profil ke Supabase Storage
- [ ] Validasi radius lokasi kantor
- [ ] Foto selfie saat absensi
- [ ] Notifikasi push
- [ ] Export laporan PDF/Excel
- [ ] Fitur admin approval
- [ ] Offline mode
- [ ] Dark mode

### Security Improvements Needed:
- [ ] Password hashing (bcrypt/argon2)
- [ ] Environment variables untuk credentials
- [ ] Session management
- [ ] Token refresh

## Catatan Penting

⚠️ **SECURITY WARNING**: 
- Password saat ini disimpan plain text di database
- Supabase credentials hardcoded di kode
- Untuk production, WAJIB implementasi security improvements di atas

## Lisensi

MIT License

## Kontributor

Dikembangkan dengan ❤️ menggunakan Flutter & Supabase
