import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/attendance_flow.dart';
import 'app/login_flow.dart';
import 'app/models.dart';
import 'app/history_screen.dart';
import 'app/settings_screen.dart';
import 'app/admin/admin_dashboard.dart';
import 'app/employee/overtime_request_list_screen.dart';

// Helper class untuk overtime authorization result
class OvertimeAuthResult {
  final bool authorized;
  final int? overtimeRequestId;
  final String message;

  OvertimeAuthResult({
    required this.authorized,
    this.overtimeRequestId,
    required this.message,
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');

  await Supabase.initialize(
    url: 'https://mlxscqpgjjayybdhxaup.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1seHNjcXBnampheXliZGh4YXVwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzkyODM3MDUsImV4cCI6MjA5NDg1OTcwNX0.cTG-K69RNMLY2kzeUedEk4RWJ0WRlvNqp1yhCuZyXlc',
    // Session persisten: tetap login saat app di-background
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
    ),
  );

  runApp(const AbsenApp());
}

class AbsenApp extends StatefulWidget {
  const AbsenApp({super.key});

  @override
  State<AbsenApp> createState() => _AbsenAppState();
}

class _AbsenAppState extends State<AbsenApp> with WidgetsBindingObserver {
  String? _employeeName;
  String? _employeeRole;
  bool _sessionChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restoreSession();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Saat app kembali dari background, tidak perlu re-login.
  /// Saat app benar-benar di-kill (detached) lalu dibuka ulang,
  /// session di Supabase akan di-sign-out sehingga user harus login.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      // App dihentikan sepenuhnya — paksa logout agar harus login ulang
      Supabase.instance.client.auth.signOut();
    }
  }

  /// Cek apakah ada session aktif saat app pertama kali dibuka.
  /// Jika ada (dari background restore), langsung masuk tanpa login ulang.
  Future<void> _restoreSession() async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session != null) {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        try {
          final response = await Supabase.instance.client
              .from('employees')
              .select('name, role')
              .eq('user_id', user.id)
              .maybeSingle();
          if (response != null && mounted) {
            setState(() {
              _employeeName = response['name'] as String;
              _employeeRole = response['role'] as String? ?? 'staff';
              _sessionChecked = true;
            });
            return;
          }
        } catch (_) {}
      }
    }
    if (mounted) {
      setState(() {
        _sessionChecked = true;
      });
    }
  }

  void _handleLoginSuccess(String employeeName, String role) {
    setState(() {
      _employeeName = employeeName;
      _employeeRole = role;
    });
  }

  void _logout() async {
    await Supabase.instance.client.auth.signOut();
    setState(() {
      _employeeName = null;
      _employeeRole = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Absen\'Aja',
      locale: const Locale('id', 'ID'),
      supportedLocales: const [
        Locale('id', 'ID'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Inter',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE87A1E),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFEBEBEB),
      ),
      home: !_sessionChecked
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : _employeeName == null
              ? LoginScreen(onVerified: _handleLoginSuccess)
              : _employeeRole == 'admin'
                  ? AdminDashboardScreen(
                      employeeName: _employeeName!,
                      onLogout: _logout,
                    )
                  : MainMenuScreen(
                      employeeName: _employeeName!,
                      onLogout: _logout,
                    ),
    );
  }
}

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({
    required this.employeeName,
    required this.onLogout,
    super.key,
  });

  final String employeeName;
  final VoidCallback onLogout;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  List<AttendanceRecord> _attendanceHistory = [];
  bool _isLoading = true;
  int _selectedIndex = 0;
  bool _hasApprovedLeaveToday = false; // Tambahan: cek izin sakit hari ini
  bool _hasApprovedOvertimeToday = false; // NEW: Track approved overtime for today
  int _pendingOvertimeCount = 0; // Track pending overtime requests

  @override
  void initState() {
    super.initState();
    _fetchData();
    _loadPendingOvertimeCount();
    _checkApprovedOvertimeToday(); // NEW: Check overtime
  }

  // NEW: Check if there's approved overtime for today
  Future<void> _checkApprovedOvertimeToday() async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final todayStr = today.toIso8601String().split('T')[0];
      
      final response = await Supabase.instance.client
          .from('overtime_requests')
          .select()
          .eq('employee_name', widget.employeeName)
          .eq('status', 'approved_by_employee')
          .eq('date', todayStr);
      
      if (mounted) {
        setState(() {
          _hasApprovedOvertimeToday = (response as List).isNotEmpty;
        });
        
        print('🕐 Overtime Check for today ($todayStr):');
        print('   Has approved overtime: $_hasApprovedOvertimeToday');
      }
    } catch (e) {
      print('❌ Error checking overtime: $e');
    }
  }

  Future<void> _fetchData() async {
    try {
      // Fetch attendance history
      final response = await Supabase.instance.client
          .from('attendance')
          .select()
          .eq('employee_name', widget.employeeName)
          .order('created_at', ascending: false);

      // Fetch leave requests untuk cek izin sakit hari ini
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      
      print('🔍 Checking leave for: ${widget.employeeName}');
      print('📅 Today: $today (${DateFormat('yyyy-MM-dd').format(today)})');
      
      // Ambil SEMUA leave request yang approved untuk karyawan ini
      final leaveResponse = await Supabase.instance.client
          .from('leave_requests')
          .select()
          .eq('employee_name', widget.employeeName)
          .eq('status', 'approved'); // Hanya yang sudah disetujui
      
      print('📋 Leave requests found: ${(leaveResponse as List).length}');
      
      // Cek apakah ada izin yang berlaku untuk hari ini
      bool hasLeaveToday = false;
      if (leaveResponse is List && leaveResponse.isNotEmpty) {
        for (var leave in leaveResponse) {
          print('   📄 Leave record: $leave');
          
          final startDateStr = leave['start_date'] as String;
          final endDateStr = leave['end_date'] as String?;
          
          // Parse dates
          final startDate = DateTime.parse(startDateStr);
          // Normalize start date ke jam 00:00 untuk comparison
          final normalizedStart = DateTime(startDate.year, startDate.month, startDate.day, 0, 0, 0);
          
          DateTime normalizedEnd;
          if (endDateStr != null && endDateStr.isNotEmpty) {
            // Parse endDate dari database (sudah dalam format yang benar)
            // Untuk izin sakit: sudah di-set ke besok jam 00:00
            // Untuk cuti: sesuai pilihan user
            normalizedEnd = DateTime.parse(endDateStr);
          } else {
            // Fallback: jika end_date null (data lama), gunakan hari berikutnya dari start
            final nextDay = normalizedStart.add(const Duration(days: 1));
            normalizedEnd = DateTime(nextDay.year, nextDay.month, nextDay.day, 0, 0, 0);
          }
          
          print('   📆 Leave period: ${DateFormat('yyyy-MM-dd HH:mm').format(normalizedStart)} to ${DateFormat('yyyy-MM-dd HH:mm').format(normalizedEnd)}');
          print('   📆 Comparing with today: ${DateFormat('yyyy-MM-dd').format(today)}');
          
          // Cek apakah today berada di antara start dan end
          // start_date (inclusive) dan end_date (exclusive - karena end_date = besok jam 00:00)
          // Contoh: izin tanggal 9 → start=9, end=10 00:00
          //   - Tanggal 9: 9 >= 9 AND 9 < 10 = TRUE ✅
          //   - Tanggal 10: 10 >= 9 AND 10 < 10 = FALSE ❌
          final isAfterOrOnStart = today.isAtSameMomentAs(normalizedStart) || today.isAfter(normalizedStart);
          final isBeforeEnd = today.isBefore(normalizedEnd);
          
          print('   🔎 isAfterOrOnStart: $isAfterOrOnStart');
          print('   🔎 isBeforeEnd: $isBeforeEnd');
          
          if (isAfterOrOnStart && isBeforeEnd) {
            print('   ✅ THIS LEAVE APPLIES TO TODAY!');
            hasLeaveToday = true;
            break;
          } else {
            print('   ❌ This leave does not apply to today');
          }
        }
      } else {
        print('   ℹ️ No approved leave requests found');
      }
      
      print('🎯 Final result - hasLeaveToday: $hasLeaveToday');

      if (mounted) {
        setState(() {
          _attendanceHistory = (response as List<dynamic>)
              .map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>))
              .toList();
          _hasApprovedLeaveToday = hasLeaveToday;
          _isLoading = false;
        });
        
        print('✨ State updated - _hasApprovedLeaveToday: $_hasApprovedLeaveToday');
      }
    } catch (e, stackTrace) {
      print('❌ Error fetching data: $e');
      print('Stack trace: $stackTrace');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  Future<void> _loadPendingOvertimeCount() async {
    try {
      final response = await Supabase.instance.client
          .from('overtime_requests')
          .select('id')
          .eq('employee_name', widget.employeeName)
          .eq('status', 'pending');
      
      if (mounted) {
        setState(() {
          _pendingOvertimeCount = (response as List).length;
        });
      }
    } catch (e) {
      // Silently fail
    }
  }

  Future<void> _saveAttendance(AttendanceRecord record) async {
    try {
      // Check overtime authorization jika hari ini weekend atau di luar jam reguler
      final now = record.timestamp;
      final isWeekend = now.weekday == DateTime.saturday || now.weekday == DateTime.sunday;
      
      bool isOvertime = false;
      int? overtimeRequestId;
      double? calculatedHours;
      
      // Import overtime validator
      final OvertimeAuthResult? overtimeAuth = isWeekend || now.hour >= 17 || now.hour < 8
          ? await _checkOvertimeAuth(widget.employeeName, now)
          : null;
      
      if (overtimeAuth != null && overtimeAuth.authorized) {
        isOvertime = true;
        overtimeRequestId = overtimeAuth.overtimeRequestId;
      }
      
      // Calculate hours jika ini check-out
      if (record.type == AttendanceType.checkOut) {
        final checkInRecord = _findMatchingCheckIn(record.timestamp);
        if (checkInRecord != null) {
          calculatedHours = _calculateDailyHours(
            checkInRecord.timestamp,
            record.timestamp,
            isOvertime: isOvertime,
          );
        }
      }
      
      // Prepare data dengan overtime fields
      final data = record.toJson();
      data['is_overtime'] = isOvertime;
      data['overtime_request_id'] = overtimeRequestId;
      data['calculated_hours'] = calculatedHours;
      
      await Supabase.instance.client.from('attendance').insert(data);
      _fetchData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan absen: $e')),
        );
      }
    }
  }
  
  // Helper: Check overtime authorization
  Future<OvertimeAuthResult?> _checkOvertimeAuth(String employeeName, DateTime timestamp) async {
    try {
      final date = DateTime(timestamp.year, timestamp.month, timestamp.day);
      
      final response = await Supabase.instance.client
          .from('overtime_requests')
          .select()
          .eq('employee_name', employeeName)
          .eq('status', 'approved_by_employee')
          .eq('date', date.toIso8601String().split('T')[0]);
      
      if ((response as List).isEmpty) {
        return null;
      }
      
      // Simple check: if there's approved overtime for this date, authorize
      final overtimeRequest = response.first;
      return OvertimeAuthResult(
        authorized: true,
        overtimeRequestId: overtimeRequest['id'] as int,
        message: 'Authorized',
      );
    } catch (e) {
      return null;
    }
  }
  
  // Helper: Find matching check-in for check-out
  AttendanceRecord? _findMatchingCheckIn(DateTime checkOutTime) {
    final today = DateTime(checkOutTime.year, checkOutTime.month, checkOutTime.day);
    
    for (final record in _attendanceHistory) {
      final recordDate = DateTime(
        record.timestamp.year,
        record.timestamp.month,
        record.timestamp.day,
      );
      
      if (record.type == AttendanceType.checkIn &&
          recordDate.isAtSameMomentAs(today) &&
          record.timestamp.isBefore(checkOutTime)) {
        return record;
      }
    }
    
    return null;
  }
  
  // Helper: Calculate daily work hours dengan auto cut-off
  double _calculateDailyHours(DateTime checkIn, DateTime checkOut, {required bool isOvertime}) {
    if (checkOut.isBefore(checkIn)) {
      return 0.0;
    }
    
    if (isOvertime) {
      // Lembur: hitung full duration
      final duration = checkOut.difference(checkIn);
      return duration.inMinutes / 60.0;
    } else {
      // Non-lembur: auto cut-off jam 17:00
      DateTime effectiveCheckOut = checkOut;
      
      final cutOffTime = DateTime(
        checkOut.year,
        checkOut.month,
        checkOut.day,
        17, 0, 0,
      );
      
      if (checkOut.isAfter(cutOffTime)) {
        effectiveCheckOut = cutOffTime;
      }
      
      final duration = effectiveCheckOut.difference(checkIn);
      final hours = duration.inMinutes / 60.0;
      
      return hours < 0 ? 0.0 : hours;
    }
  }

  Future<void> _saveLeaveRequest(LeaveRequest request) async {
    try {
      // Debug log untuk verifikasi data yang akan dikirim
      final jsonData = request.toJson();
      print('📤 Sending Leave Request to Database:');
      print('   JSON: $jsonData');
      print('   end_date value: ${jsonData['end_date']}');
      print('   Is end_date null? ${jsonData['end_date'] == null}');
      
      await Supabase.instance.client
          .from('leave_requests')
          .insert(jsonData);
      
      // Refresh data untuk update status izin
      await _fetchData();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengajuan berhasil dikirim')),
        );
      }
    } catch (e) {
      print('❌ Error saving leave request: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Gagal mengirim pengajuan: Pastikan tabel Supabase sudah dibuat')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHomePage(),
      AttendanceHistoryScreen(
        employeeName: widget.employeeName,
        attendanceHistory: _attendanceHistory,
      ),
      SettingsScreen(
        employeeName: widget.employeeName,
        onLogout: widget.onLogout,
      ),
    ];

    return Scaffold(
      body: pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        selectedItemColor: const Color(0xFFE87A1E),
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history),
            label: 'Riwayat',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }

  Widget _buildHomePage() {
    final latestAttendance =
        _attendanceHistory.isEmpty ? null : _attendanceHistory.first;

    // Cek apakah hari ini sudah check-in
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    // Cek apakah hari ini Sabtu (6) atau Minggu (7)
    final isWeekend = now.weekday == DateTime.saturday || now.weekday == DateTime.sunday;
    
    // Weekend access hanya allowed jika ada approved overtime
    final weekendBlocked = isWeekend && !_hasApprovedOvertimeToday;
    
    bool hasCheckedInToday = false;
    bool hasCheckedOutToday = false;
    
    if (latestAttendance != null) {
      final latestDate = DateTime(
        latestAttendance.timestamp.year,
        latestAttendance.timestamp.month,
        latestAttendance.timestamp.day,
      );
      
      if (latestDate.isAtSameMomentAs(today)) {
        if (latestAttendance.type == AttendanceType.checkIn) {
          hasCheckedInToday = true;
        } else if (latestAttendance.type == AttendanceType.checkOut) {
          hasCheckedInToday = true;
          hasCheckedOutToday = true;
        }
      }
    }

    // Debug log
    print('🏠 Building HomePage:');
    print('   _hasApprovedLeaveToday: $_hasApprovedLeaveToday');
    print('   _hasApprovedOvertimeToday: $_hasApprovedOvertimeToday');
    print('   isWeekend: $isWeekend');
    print('   weekendBlocked: $weekendBlocked');
    print('   hasCheckedInToday: $hasCheckedInToday');
    print('   Button should be enabled: ${!weekendBlocked && !hasCheckedInToday && !_hasApprovedLeaveToday}');

    // Status Text
    String statusText = "Belum absen masuk";
    if (_hasApprovedLeaveToday) {
      statusText = "Anda sedang izin/cuti hari ini";
    } else if (weekendBlocked) {
      statusText = "Hari ini libur (${now.weekday == DateTime.saturday ? 'Sabtu' : 'Minggu'})";
    } else if (_hasApprovedOvertimeToday && isWeekend) {
      statusText = "Lembur hari ini (${now.weekday == DateTime.saturday ? 'Sabtu' : 'Minggu'})";
    } else if (latestAttendance != null) {
      final latestDate = DateTime(
        latestAttendance.timestamp.year,
        latestAttendance.timestamp.month,
        latestAttendance.timestamp.day,
      );
      
      if (latestDate.isAtSameMomentAs(today)) {
        final timeStr =
            DateFormat('HH : mm', 'id_ID').format(latestAttendance.timestamp);
        if (latestAttendance.type == AttendanceType.checkIn) {
          statusText = "Anda sudah absen masuk jam $timeStr";
        } else {
          statusText = "Anda sudah absen keluar jam $timeStr";
        }
      }
    }

    final timeFormatted = DateFormat('HH : mm', 'id_ID').format(now);
    final dateFormatted = DateFormat('EEEE\nd MMMM yyyy', 'id_ID').format(now);

    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetchData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      child: Column(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                height: 30,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE87A1E),
                                  borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(12)),
                                ),
                              ),
                              Positioned(
                                top: -8,
                                left: 40,
                                child: Container(
                                  width: 12,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE87A1E),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: -8,
                                right: 40,
                                child: Container(
                                  width: 12,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE87A1E),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 20),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  timeFormatted,
                                  style: const TextStyle(
                                    fontSize: 48,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.black,
                                    letterSpacing: 2,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Container(
                                  width: 4,
                                  height: 48,
                                  color: Colors.black,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                    dateFormatted,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          _isLoading
                              ? const Padding(
                                  padding: EdgeInsets.only(bottom: 20),
                                  child: CircularProgressIndicator())
                              : Text(
                                  statusText,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  const SizedBox(height: 32),
                  
                  // Absen Masuk - allow if approved overtime on weekend
                  _buildActionButton(
                    title: 'Absen Masuk',
                    subtitle: _hasApprovedLeaveToday 
                        ? 'Tidak dapat absen karena sedang izin/cuti'
                        : _hasApprovedOvertimeToday && isWeekend
                            ? 'Lembur disetujui - silakan absen masuk'
                            : 'Silahkan lakukan absen masuk terlebih dahulu',
                    iconData: Icons.login_rounded,
                    barColor: const Color(0xFF28B485),
                    isEnabled: !weekendBlocked && !hasCheckedInToday && !_hasApprovedLeaveToday,
                    onTap: () async {
                      // Cek kondisi
                      if (_hasApprovedLeaveToday) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Tidak dapat melakukan absen karena Anda sedang izin/cuti hari ini'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      
                      if (weekendBlocked) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Hari ${now.weekday == DateTime.saturday ? 'Sabtu' : 'Minggu'} adalah hari libur'),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }
                      
                      if (hasCheckedInToday) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Anda sudah melakukan absen masuk hari ini'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      
                      // Proses absen masuk
                      final result =
                          await Navigator.of(context).push<AttendanceRecord>(
                        MaterialPageRoute<AttendanceRecord>(
                          builder: (_) => AttendanceScreen(
                            employeeName: widget.employeeName,
                            type: AttendanceType.checkIn,
                          ),
                        ),
                      );
                      if (result != null) {
                        _saveAttendance(result);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  
                  // Absen Keluar - allow if approved overtime on weekend
                  _buildActionButton(
                    title: 'Absen Keluar',
                    subtitle: _hasApprovedLeaveToday 
                        ? 'Tidak dapat absen karena sedang izin/cuti'
                        : 'Silahkan lakukan absen keluar jika selesai',
                    iconData: Icons.logout_rounded,
                    barColor: const Color(0xFFE87A1E),
                    isEnabled: !weekendBlocked && hasCheckedInToday && !hasCheckedOutToday && !_hasApprovedLeaveToday,
                    onTap: () async {
                      // Cek kondisi
                      if (_hasApprovedLeaveToday) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Tidak dapat melakukan absen karena Anda sedang izin/cuti hari ini'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      
                      if (weekendBlocked) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Hari ${now.weekday == DateTime.saturday ? 'Sabtu' : 'Minggu'} adalah hari libur'),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }
                      
                      if (!hasCheckedInToday) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Anda belum melakukan absen masuk'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      
                      if (hasCheckedOutToday) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Anda sudah melakukan absen keluar hari ini'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      
                      // Proses absen keluar
                      final result =
                          await Navigator.of(context).push<AttendanceRecord>(
                        MaterialPageRoute<AttendanceRecord>(
                          builder: (_) => AttendanceScreen(
                            employeeName: widget.employeeName,
                            type: AttendanceType.checkOut,
                          ),
                        ),
                      );
                      if (result != null) {
                        _saveAttendance(result);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  
                  // Izin Cuti/Sakit - disabled on weekend
                  _buildActionButton(
                    title: 'Izin Cuti/Sakit',
                    subtitle: 'Ajukan izin jika tidak bisa hadir',
                    iconData: Icons.event_busy_rounded,
                    barColor: const Color(0xFF900000),
                    isEnabled: !isWeekend && !hasCheckedInToday,
                    onTap: () async {
                      // Cek kondisi
                      if (isWeekend) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Hari ${now.weekday == DateTime.saturday ? 'Sabtu' : 'Minggu'} adalah hari libur'),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }
                      
                      if (hasCheckedInToday) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Tidak bisa mengajukan izin karena sudah absen masuk'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      
                      // Proses izin
                      final result =
                          await Navigator.of(context).push<LeaveRequest>(
                        MaterialPageRoute<LeaveRequest>(
                          builder: (_) => LeaveRequestScreen(
                            employeeName: widget.employeeName,
                          ),
                        ),
                      );
                      if (result != null) {
                        _saveLeaveRequest(result);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  
                  // Permintaan Lembur - dengan badge jika ada pending
                  _buildActionButton(
                    title: 'Permintaan Lembur',
                    subtitle: _pendingOvertimeCount > 0 
                        ? '$_pendingOvertimeCount permintaan baru'
                        : 'Lihat permintaan lembur dari admin',
                    iconData: Icons.access_time_filled,
                    barColor: const Color(0xFF2196F3),
                    isEnabled: true,
                    badge: _pendingOvertimeCount > 0 ? _pendingOvertimeCount : null,
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => OvertimeRequestListScreen(
                            employeeName: widget.employeeName,
                          ),
                        ),
                      );
                      // Refresh data setelah kembali
                      _loadPendingOvertimeCount();
                      _checkApprovedOvertimeToday(); // NEW: Reload overtime status
                    },
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 20, right: 20, bottom: 20),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFE87A1E),
                borderRadius: BorderRadius.circular(40),
              ),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: Colors.white,
                    child: Icon(
                      Icons.person_outline,
                      size: 32,
                      color: Colors.indigo.shade800,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.employeeName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Karyawan WFH',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String title,
    required String subtitle,
    required IconData iconData,
    required Color barColor,
    required VoidCallback onTap,
    bool isEnabled = true,
    int? badge, // Optional badge count
  }) {
    return Opacity(
      opacity: isEnabled ? 1.0 : 0.5,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              )
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                    child: Icon(
                      iconData,
                      size: 40,
                      color: isEnabled ? const Color(0xFF6B1B9A) : Colors.grey,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: isEnabled ? const Color(0xFFE87A1E) : Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: isEnabled 
                                ? const Color(0xFFE87A1E).withValues(alpha: 0.6)
                                : Colors.grey.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 16,
                    height: 90,
                    color: isEnabled ? barColor : Colors.grey,
                  ),
                ],
              ),
              // Badge indicator (top-right corner)
              if (badge != null && badge > 0)
                Positioned(
                  top: 8,
                  right: 24,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withValues(alpha: 0.3),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      badge.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

}
