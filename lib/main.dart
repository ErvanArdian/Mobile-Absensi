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

  runApp(const AbsensiApp());
}

class AbsensiApp extends StatefulWidget {
  const AbsensiApp({super.key});

  @override
  State<AbsensiApp> createState() => _AbsensiAppState();
}

class _AbsensiAppState extends State<AbsensiApp> with WidgetsBindingObserver {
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

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    try {
      final response = await Supabase.instance.client
          .from('attendance')
          .select()
          .eq('employee_name', widget.employeeName)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _attendanceHistory = (response as List<dynamic>)
              .map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>))
              .toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _saveAttendance(AttendanceRecord record) async {
    try {
      await Supabase.instance.client.from('attendance').insert(record.toJson());
      _fetchData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Gagal menyimpan absen: Pastikan tabel Supabase sudah dibuat')),
        );
      }
    }
  }

  Future<void> _saveLeaveRequest(LeaveRequest request) async {
    try {
      await Supabase.instance.client
          .from('leave_requests')
          .insert(request.toJson());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengajuan berhasil dikirim')),
      );
    } catch (e) {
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

    // Status Text
    String statusText = "Belum absensi masuk";
    if (isWeekend) {
      statusText = "Hari ini libur (${now.weekday == DateTime.saturday ? 'Sabtu' : 'Minggu'})";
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
            child: SingleChildScrollView(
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
                  
                  // Absen Masuk - selalu tampil
                  _buildActionButton(
                    title: 'Absen Masuk',
                    subtitle: 'Silahkan lakukan absen masuk terlebih dahulu',
                    iconData: Icons.login_rounded,
                    barColor: const Color(0xFF28B485),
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
                            content: Text('Anda sudah melakukan absensi masuk hari ini'),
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
                  
                  // Absen Keluar - selalu tampil
                  _buildActionButton(
                    title: 'Absen Keluar',
                    subtitle: 'Silahkan lakukan absen keluar jika selesai',
                    iconData: Icons.logout_rounded,
                    barColor: const Color(0xFFE87A1E),
                    isEnabled: !isWeekend && hasCheckedInToday && !hasCheckedOutToday,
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
                      
                      if (!hasCheckedInToday) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Anda belum melakukan absensi masuk'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      
                      if (hasCheckedOutToday) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Anda sudah melakukan absensi keluar hari ini'),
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
                  
                  // Izin Cuti/Sakit - selalu tampil, hanya bisa diakses jika belum absen masuk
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
                  const SizedBox(height: 20),
                ],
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
          child: Row(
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
        ),
      ),
    );
  }

}
