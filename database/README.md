# Database Migrations

## Cara Menjalankan Migration

### Migration 001: Create Tables
**File**: `migrations/001_create_overtime_tables.sql`

#### 1. Login ke Supabase Dashboard
1. Buka https://supabase.com/dashboard
2. Pilih project: Mobile Absensi
3. Klik "SQL Editor" di sidebar kiri

#### 2. Jalankan Migration Script
1. Buka file `migrations/001_create_overtime_tables.sql`
2. Copy seluruh isi file
3. Paste ke SQL Editor di Supabase
4. Klik tombol "Run" atau tekan `Ctrl+Enter`

#### 3. Verifikasi Migration
Setelah migration berhasil, Anda akan melihat message:
```
Migration Status:
  overtime_requests table: 1 (expected: 1)
  attendance new columns: 3 (expected: 3)
Migration completed successfully!
```

### Migration 002: Add RLS Policies (WAJIB!)
**File**: `migrations/002_add_rls_policies.sql`

⚠️ **PENTING**: Migration ini WAJIB dijalankan setelah migration 001, jika tidak akan muncul error saat create overtime request!

#### 1. Jalankan RLS Policy Script
1. Buka file `migrations/002_add_rls_policies.sql`
2. Copy seluruh isi file
3. Paste ke SQL Editor di Supabase
4. Klik tombol "Run" atau tekan `Ctrl+Enter`

#### 2. Verifikasi RLS Policies
Setelah berhasil, Anda akan melihat list policies di output dan message:
```
RLS Policies created successfully!
Policies for overtime_requests: 4 (INSERT, SELECT for admin, SELECT for employee, UPDATE for employee)
Policies for attendance: 2 (INSERT, SELECT)
```

#### 3. Cek Policies di Dashboard (Optional)
1. Klik "Authentication" → "Policies"
2. Filter by table: `overtime_requests`
3. Pastikan ada 4 policies:
   - ✅ Admin can create overtime requests (INSERT)
   - ✅ Admin can view all overtime requests (SELECT)
   - ✅ Employees can view their own overtime requests (SELECT)
   - ✅ Employees can update their own overtime status (UPDATE)

### 4. Cek Tabel di Database
1. Klik "Table Editor" di sidebar
2. Pastikan tabel berikut ada:
   - ✅ `overtime_requests` (table baru)
   - ✅ `attendance` (modified - ada 3 kolom baru)

### 5. Verify Columns

**Tabel `overtime_requests`** harus punya kolom:
- id (int8, primary key)
- employee_name (text)
- date (date)
- start_time (time)
- end_time (time)
- task_description (text)
- status (text)
- created_by_admin (text)
- created_at (timestamptz)
- responded_at (timestamptz, nullable)

**Tabel `attendance`** harus punya kolom tambahan:
- is_overtime (bool, default: false)
- overtime_request_id (int8, nullable, FK to overtime_requests)
- calculated_hours (numeric(5,2), nullable)

## Rollback Migration

Jika terjadi masalah, Anda bisa rollback dengan menjalankan script di bagian "Rollback Script" pada file migration.

**⚠️ WARNING**: Rollback akan menghapus semua data overtime!

## Troubleshooting

### Error: "new row violates row-level security policy" (Code 42501)
**Penyebab**: RLS policies belum ditambahkan untuk tabel `overtime_requests`

**Solusi**: 
1. Jalankan migration 002: `002_add_rls_policies.sql`
2. Hot restart aplikasi Flutter
3. Coba create overtime request lagi

### Error: "column already exists"
Jika muncul error ini, berarti migration sudah pernah dijalankan sebelumnya. Cek apakah tabel dan kolom sudah ada di database.

### Error: "relation does not exist"
Pastikan tabel `attendance` dan `employees` sudah ada sebelum menjalankan migration.

### Error: "constraint already exists"
Gunakan `IF NOT EXISTS` atau drop constraint terlebih dahulu sebelum membuat yang baru.

## Next Steps

Setelah migration berhasil:
1. Hot Restart aplikasi Flutter
2. Test fitur overtime management dari menu admin
3. Create test overtime request
4. Test approve/reject dari karyawan
