# 🔧 Troubleshooting: "Gagal terhubung ke server"

## ❌ Error yang Anda alami:
```
Gagal terhubung ke server. Periksa koneksi internet.
```

## 🔍 Kemungkinan Penyebab & Solusi:

### 1. ✅ Tabel Belum Dibuat di Supabase (PALING SERING)

#### Cara Cek:
1. Buka https://supabase.com/dashboard
2. Login dan pilih project Anda
3. Klik **"Table Editor"** di sidebar kiri
4. Lihat apakah ada 3 tabel:
   - `employees`
   - `attendance`
   - `leave_requests`

#### Jika Tabel TIDAK ADA:
1. Klik **"SQL Editor"** di sidebar
2. Klik **"New Query"**
3. Buka file `supabase_schema.sql` di project
4. Copy **SEMUA ISI FILE** (Ctrl+A, Ctrl+V)
5. Paste di SQL Editor
6. Klik **"Run"** (atau Ctrl+Enter)
7. Tunggu sampai muncul "Success"
8. Kembali ke **"Table Editor"** dan cek lagi

#### Jika Tabel ADA tapi KOSONG:
1. Klik tabel **"employees"**
2. Pastikan ada 4 baris data (admin, ervan, budi, sari)
3. Jika kosong, jalankan SQL ini di SQL Editor:

```sql
INSERT INTO employees (name, password, role) VALUES
  ('admin', '123456', 'admin'),
  ('ervan', '123456', 'staff'),
  ('budi', '123456', 'staff'),
  ('sari', '123456', 'staff')
ON CONFLICT (name) DO NOTHING;
```

---

### 2. ✅ RLS (Row Level Security) Belum Dikonfigurasi

#### Cara Cek:
1. Di Supabase Dashboard, klik **"Authentication"** → **"Policies"**
2. Pilih tabel **"employees"**
3. Pastikan ada policy: **"Allow all for anon"**

#### Jika Policy TIDAK ADA:
Jalankan SQL ini di SQL Editor:

```sql
-- Aktifkan RLS
ALTER TABLE employees ENABLE ROW LEVEL SECURITY;
ALTER TABLE attendance ENABLE ROW LEVEL SECURITY;
ALTER TABLE leave_requests ENABLE ROW LEVEL SECURITY;

-- Buat policy untuk anon
DROP POLICY IF EXISTS "Allow all for anon" ON employees;
CREATE POLICY "Allow all for anon" ON employees
  FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Allow all for anon" ON attendance;
CREATE POLICY "Allow all for anon" ON attendance
  FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Allow all for anon" ON leave_requests;
CREATE POLICY "Allow all for anon" ON leave_requests
  FOR ALL USING (true) WITH CHECK (true);
```

---

### 3. ✅ Koneksi Internet

#### Cara Cek:
1. Buka browser
2. Akses https://mlxscqpgjjayydbhxaup.supabase.co
3. Jika muncul halaman Supabase, koneksi OK
4. Jika tidak bisa diakses, cek:
   - Firewall
   - Antivirus
   - Proxy settings

---

### 4. ✅ Credentials Salah

#### Cara Cek:
1. Buka Supabase Dashboard
2. Klik **"Settings"** → **"API"**
3. Bandingkan dengan yang ada di `lib/main.dart`:

**Di Supabase Dashboard:**
- Project URL: `https://mlxscqpgjjayydbhxaup.supabase.co`
- anon public key: `eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...`

**Di lib/main.dart (baris 17-22):**
```dart
await Supabase.initialize(
  url: 'https://mlxscqpgjjayydbhxaup.supabase.co',
  anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...',
);
```

Pastikan **SAMA PERSIS** (tidak ada spasi, tidak ada karakter tambahan)

---

### 5. ✅ Flutter Cache Issue

#### Solusi:
```bash
cd "c:\mobile\Mobile Absensi"
flutter clean
flutter pub get
flutter run
```

---

## 🧪 Test Manual di Supabase

Untuk memastikan database berfungsi, test manual di Supabase:

### Test 1: Query Employees
1. Buka **"SQL Editor"**
2. Jalankan query ini:
```sql
SELECT * FROM employees;
```
3. Harusnya muncul 4 baris data

### Test 2: Test Login Query
```sql
SELECT * FROM employees 
WHERE name = 'admin' AND password = '123456';
```
3. Harusnya muncul 1 baris (user admin)

### Test 3: Test Insert Attendance
```sql
INSERT INTO attendance (employee_name, type, latitude, longitude, note)
VALUES ('admin', 'checkIn', -6.2088, 106.8456, 'Test absensi');
```
4. Harusnya berhasil tanpa error

---

## 📱 Test di Aplikasi dengan Log

Saya sudah menambahkan debug log. Setelah restart aplikasi:

1. Buka terminal/command prompt
2. Jalankan:
```bash
flutter run
```
3. Coba login dengan admin/123456
4. Lihat output di terminal, cari baris yang dimulai dengan:
   - 🚀 DEBUG: Memulai inisialisasi Supabase...
   - ✅ DEBUG: Supabase berhasil diinisialisasi!
   - 🔍 DEBUG: Mencoba login dengan username: admin
   - 🔍 DEBUG: Response dari Supabase: ...

5. **Copy semua output** dan kirim ke saya untuk analisis

---

## 🎯 Checklist Lengkap

Pastikan semua ini sudah dilakukan:

- [ ] Project Supabase sudah dibuat
- [ ] SQL schema sudah dijalankan (file `supabase_schema.sql`)
- [ ] Tabel `employees`, `attendance`, `leave_requests` sudah ada
- [ ] Tabel `employees` ada 4 data (admin, ervan, budi, sari)
- [ ] RLS policies sudah dikonfigurasi
- [ ] URL dan anon key sudah benar di `lib/main.dart`
- [ ] Internet connection OK
- [ ] Flutter clean & pub get sudah dijalankan
- [ ] Aplikasi sudah di-restart

---

## 💡 Jika Masih Belum Berhasil

Kirim ke saya:
1. Screenshot Table Editor Supabase (list tabel)
2. Screenshot isi tabel `employees`
3. Output terminal saat `flutter run` dan coba login
4. Screenshot error message di aplikasi

Saya akan bantu debug lebih lanjut! 🚀
