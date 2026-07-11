import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:excel/excel.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:universal_html/html.dart' as html;

// ==================== DATA MODELS ====================

class MonthlyAttendanceReport {
  final String month;
  final int year;
  final DateTime generatedAt;
  final ReportStatistics statistics;
  final List<EmployeeAttendanceData> employeeData;

  MonthlyAttendanceReport({
    required this.month,
    required this.year,
    required this.generatedAt,
    required this.statistics,
    required this.employeeData,
  });
}

class ReportStatistics {
  final int totalEmployees;
  final int totalWorkingDays;
  final int totalPresent;
  final int totalAbsent;
  final int totalLeave;
  final int totalLate;
  final double attendancePercentage;

  ReportStatistics({
    required this.totalEmployees,
    required this.totalWorkingDays,
    required this.totalPresent,
    required this.totalAbsent,
    required this.totalLeave,
    required this.totalLate,
    required this.attendancePercentage,
  });
}

class EmployeeAttendanceData {
  final String employeeId;
  final String employeeName;
  final String role;
  final int totalPresent;
  final int onTime;
  final int late;
  final int absent;
  final int leave; // Cuti/vacation
  final int sick; // Sakit/sick
  final double totalRegularHours; // Total jam kerja reguler
  final double totalOvertimeHours; // Total jam lembur
  final double totalHours; // Total kombinasi (reguler + lembur)
  final double attendancePercentage; // Formula baru: (totalHours / 160) * 100

  EmployeeAttendanceData({
    required this.employeeId,
    required this.employeeName,
    required this.role,
    required this.totalPresent,
    required this.onTime,
    required this.late,
    required this.absent,
    required this.leave,
    required this.sick,
    required this.totalRegularHours,
    required this.totalOvertimeHours,
    required this.totalHours,
    required this.attendancePercentage,
  });
}

// ==================== REPORT DATA GENERATION ====================

Future<MonthlyAttendanceReport> generateMonthlyReport(
  DateTime selectedDate,
) async {
  final firstDay = DateTime(selectedDate.year, selectedDate.month, 1);
  final lastDay = DateTime(selectedDate.year, selectedDate.month + 1, 0);

  // Calculate working days (exclude weekends)
  int workingDays = 0;
  for (var day = firstDay;
      day.isBefore(lastDay) || day.isAtSameMomentAs(lastDay);
      day = day.add(const Duration(days: 1))) {
    if (day.weekday != DateTime.saturday && day.weekday != DateTime.sunday) {
      workingDays++;
    }
  }

  // Get all employees (including all roles)
  print('📊 Report Generation Debug:');
  print('   Querying all employees...');
  
  final employeesResponse = await Supabase.instance.client
      .from('employees')
      .select('*'); // Ambil semua karyawan tanpa filter role
  
  print('   Date range: $firstDay to $lastDay');
  print('   Working days: $workingDays');
  print('   Employees raw response: ${employeesResponse.toString()}');
  print('   Employees count: ${(employeesResponse as List).length}');
  
  // Debug: print first employee to see column names
  if ((employeesResponse as List).isNotEmpty) {
    final firstEmp = employeesResponse[0];
    print('   ✓ First employee columns: ${firstEmp.keys.toList()}');
    print('   ✓ First employee data: $firstEmp');
  } else {
    print('   ✗ NO EMPLOYEES FOUND!');
    print('   Checking all employees (any role)...');
    
    // Try without role filter to see if there are any employees
    final allEmployees = await Supabase.instance.client
        .from('employees')
        .select('*')
        .limit(5);
    
    print('   Total employees (all roles): ${(allEmployees as List).length}');
    if ((allEmployees as List).isNotEmpty) {
      print('   Sample employee: ${allEmployees[0]}');
      print('   Available roles: ${allEmployees.map((e) => e['role']).toSet().toList()}');
    } else {
      print('   ✗ NO EMPLOYEES AT ALL in database!');
    }
  }
  
  // Sort in Dart instead of database (to avoid potential column name issues)
  final employees = (employeesResponse as List)
    ..sort((a, b) {
      // Try different possible column names (with null safety)
      final nameA = (a['full_name'] ?? a['name'] ?? a['fullname'] ?? '') as String? ?? '';
      final nameB = (b['full_name'] ?? b['name'] ?? b['fullname'] ?? '') as String? ?? '';
      return nameA.toLowerCase().compareTo(nameB.toLowerCase());
    });

  // Get attendance records for the month
  print('   Querying attendance records...');
  final attendance = await Supabase.instance.client
      .from('attendance')
      .select()
      .gte('created_at', firstDay.toUtc().toIso8601String())
      .lte('created_at', lastDay.toUtc().toIso8601String());
  
  print('   ✓ Attendance records: ${(attendance as List).length}');
  
  // Debug first attendance record
  if ((attendance as List).isNotEmpty) {
    final firstAtt = attendance[0];
    print('   Sample attendance columns: ${firstAtt.keys.toList()}');
    print('   Sample attendance: $firstAtt');
  } else {
    print('   ✗ NO ATTENDANCE records for this month!');
    
    // Check if there's any attendance at all
    final anyAttendance = await Supabase.instance.client
        .from('attendance')
        .select()
        .limit(5);
    
    print('   Total attendance (all time): ${(anyAttendance as List).length}');
    if ((anyAttendance as List).isNotEmpty) {
      print('   Sample: ${anyAttendance[0]}');
    }
  }

  // Get leave requests (approved only) for the month
  print('   Querying leave requests...');
  final leaveRequests = await Supabase.instance.client
      .from('leave_requests')
      .select()
      .eq('status', 'approved')
      .gte('start_date', firstDay.toIso8601String())
      .lte('start_date', lastDay.toIso8601String());
  
  print('   ✓ Leave requests: ${(leaveRequests as List).length}');

  // Process data for each employee
  List<EmployeeAttendanceData> employeeDataList = [];
  int totalPresent = 0;
  int totalLate = 0;
  int totalLeave = 0;

  for (var emp in employees) {
    // Try different possible column names for employee name (with null safety)
    final empNameRaw = emp['name'] ?? emp['full_name'] ?? emp['fullname'] ?? emp['username'];
    if (empNameRaw == null) {
      print('   ⚠️ Skipping employee with null name: $emp');
      continue; // Skip this employee
    }
    
    final empName = empNameRaw as String;
    // Use database ID as the primary ID
    final empId = emp['id']?.toString() ?? '';
    final empRole = (emp['role'] as String?) ?? 'employee';

    print('   Processing employee: $empName (ID: $empId, Role: $empRole)');

    // Count attendance - try matching with different possible employee identifiers
    final empAttendance = attendance.where((a) {
      final attEmpName = a['employee_name'] as String?;
      if (attEmpName == null) return false;
      
      // Try matching with: name (primary), full_name, username, id
      return attEmpName.toLowerCase() == empName.toLowerCase() || 
             attEmpName.toLowerCase() == empId.toLowerCase() ||
             attEmpName.toLowerCase() == (emp['name'] ?? '').toString().toLowerCase() ||
             attEmpName.toLowerCase() == (emp['full_name'] ?? '').toString().toLowerCase() ||
             attEmpName.toLowerCase() == (emp['username'] ?? '').toString().toLowerCase();
    }).toList();
    
    print('     - Found ${empAttendance.length} attendance records');
    
    // Debug: print first record if exists
    if (empAttendance.isNotEmpty) {
      final firstAtt = empAttendance.first;
      print('     - First record: type=${firstAtt['type']}, employee_name=${firstAtt['employee_name']}');
      print('     - created_at: ${firstAtt['created_at']}');
    } else {
      print('     - No attendance records found for this employee name');
    }

    // Count unique days (check-in only)
    Set<String> presentDays = {};
    int lateCount = 0;

    for (var att in empAttendance) {
      // Check for both 'check_in' and 'checkIn' formats
      final typeValue = att['type'] as String?;
      if (typeValue == 'check_in' || typeValue == 'checkIn') {
        // Use 'created_at' field (attendance table doesn't have 'timestamp')
        final timestampStr = att['created_at'] as String;
        final timestamp = DateTime.parse(timestampStr);
        final dateKey = '${timestamp.year}-${timestamp.month}-${timestamp.day}';
        presentDays.add(dateKey);

        // Check if late (> 08:30) - use local time
        final localTime = timestamp.toLocal();
        // Late if hour > 8, or hour == 8 but minute > 30
        if (localTime.hour > 8 || (localTime.hour == 8 && localTime.minute > 30)) {
          lateCount++;
        }
      }
    }

    final daysPresent = presentDays.length;
    final onTime = daysPresent - lateCount;

    // Count sick and vacation days separately from leave_requests table
    Set<String> sickDays = {};
    Set<String> vacationDays = {};
    
    // Check leave_requests table
    final empLeaves = leaveRequests.where((l) {
      final leaveEmpName = l['employee_name'] as String?;
      if (leaveEmpName == null) return false;
      
      // Try matching with different employee identifiers (case-insensitive)
      return leaveEmpName.toLowerCase() == empName.toLowerCase() || 
             leaveEmpName.toLowerCase() == empId.toLowerCase() ||
             leaveEmpName.toLowerCase() == (emp['name'] ?? '').toString().toLowerCase() ||
             leaveEmpName.toLowerCase() == (emp['full_name'] ?? '').toString().toLowerCase() ||
             leaveEmpName.toLowerCase() == (emp['username'] ?? '').toString().toLowerCase();
    }).toList();

    for (var leave in empLeaves) {
      final leaveType = leave['type'] as String?;
      final startDate = DateTime.parse(leave['start_date']);
      final endDate = leave['end_date'] != null
          ? DateTime.parse(leave['end_date'])
          : startDate;

      // Count working days in leave period
      for (var day = startDate;
          day.isBefore(endDate.add(const Duration(days: 1)));
          day = day.add(const Duration(days: 1))) {
        if (day.weekday != DateTime.saturday &&
            day.weekday != DateTime.sunday &&
            day.isAfter(firstDay.subtract(const Duration(days: 1))) &&
            day.isBefore(lastDay.add(const Duration(days: 1)))) {
          final dateKey = '${day.year}-${day.month}-${day.day}';
          
          // Pisahkan berdasarkan tipe
          if (leaveType == 'sick') {
            sickDays.add(dateKey);
          } else if (leaveType == 'vacation') {
            vacationDays.add(dateKey);
          }
        }
      }
    }
    
    final totalSickDays = sickDays.length;
    final totalVacationDays = vacationDays.length;
    final totalLeaveDays = totalSickDays + totalVacationDays;

    final absent = workingDays - daysPresent - totalLeaveDays;

    // Calculate work hours from attendance records (using calculated_hours column)
    double totalRegularHours = 0.0;
    double totalOvertimeHours = 0.0;

    for (var att in empAttendance) {
      // Only count check_out records yang sudah memiliki calculated_hours
      final typeValue = att['type'] as String?;
      if (typeValue == 'check_out' || typeValue == 'checkOut') {
        final calculatedHours = att['calculated_hours'];
        final isOvertime = att['is_overtime'] as bool? ?? false;

        if (calculatedHours != null) {
          final hours = (calculatedHours is int) 
              ? calculatedHours.toDouble() 
              : (calculatedHours as num).toDouble();
          
          if (isOvertime) {
            totalOvertimeHours += hours;
          } else {
            totalRegularHours += hours;
          }
        }
      }
    }

    final totalHours = totalRegularHours + totalOvertimeHours;
    
    // Formula baru: (total jam kerja / 160) × 100%
    // Baseline 160 jam = 100%, bisa > 100% jika ada lembur
    final percentage = (totalHours / 160.0) * 100.0;

    employeeDataList.add(EmployeeAttendanceData(
      employeeId: empId,
      employeeName: empName,
      role: empRole,
      totalPresent: daysPresent,
      onTime: onTime,
      late: lateCount,
      absent: absent < 0 ? 0 : absent,
      leave: totalVacationDays, // Hanya vacation
      sick: totalSickDays, // Hanya sick
      totalRegularHours: totalRegularHours,
      totalOvertimeHours: totalOvertimeHours,
      totalHours: totalHours,
      attendancePercentage: percentage.toDouble(),
    ));
    
    print('     - Result: Present=$daysPresent, Late=$lateCount, Vacation=$totalVacationDays, Sick=$totalSickDays, Absent=$absent');
    print('     - Hours: Regular=${totalRegularHours.toStringAsFixed(2)}h, Overtime=${totalOvertimeHours.toStringAsFixed(2)}h, Total=${totalHours.toStringAsFixed(2)}h, %=${percentage.toStringAsFixed(1)}%');

    totalPresent += daysPresent;
    totalLate += lateCount;
    totalLeave += totalLeaveDays;
  }
  
  print('📊 Final totals: Present=$totalPresent, Late=$totalLate, Leave=$totalLeave');

  final totalAbsent = (workingDays * employees.length) - totalPresent - totalLeave;
  final overallPercentage = (workingDays * employees.length) > 0
      ? (totalPresent / (workingDays * employees.length)) * 100
      : 0.0;

  return MonthlyAttendanceReport(
    month: DateFormat('MMMM', 'id_ID').format(selectedDate),
    year: selectedDate.year,
    generatedAt: DateTime.now(),
    statistics: ReportStatistics(
      totalEmployees: employees.length,
      totalWorkingDays: workingDays,
      totalPresent: totalPresent,
      totalAbsent: totalAbsent < 0 ? 0 : totalAbsent,
      totalLeave: totalLeave,
      totalLate: totalLate,
      attendancePercentage: overallPercentage.toDouble(),
    ),
    employeeData: employeeDataList,
  );
}

// ==================== PDF EXPORT ====================

Future<String?> exportToPDF(MonthlyAttendanceReport report) async {
  final pdf = pw.Document();

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape, // Landscape for more columns
      margin: const pw.EdgeInsets.all(32),
      build: (context) => [
        // Header
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'LAPORAN REKAPITULASI KEHADIRAN KARYAWAN',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Periode: ${report.month} ${report.year} | Format: Cetak PDF Aplikasi Absen\'aja',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
            pw.SizedBox(height: 16),
            pw.Divider(thickness: 2),
          ],
        ),

        pw.SizedBox(height: 16),

        // Rangkuman Akumulasi Kehadiran Section
        pw.Text(
          'Rangkuman Akumulasi Kehadiran',
          style: pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 8),

        // Table
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400),
          columnWidths: {
            0: const pw.FixedColumnWidth(50), // ID
            1: const pw.FlexColumnWidth(2), // Nama
            2: const pw.FixedColumnWidth(65), // Role
            3: const pw.FixedColumnWidth(45), // Total Hari
            4: const pw.FixedColumnWidth(35), // Hadir
            5: const pw.FixedColumnWidth(35), // Cuti
            6: const pw.FixedColumnWidth(35), // Sakit
            7: const pw.FixedColumnWidth(40), // Tidak Hadir
            8: const pw.FixedColumnWidth(45), // Terlambat
            9: const pw.FixedColumnWidth(50), // Jam Reguler
            10: const pw.FixedColumnWidth(50), // Jam Lembur
            11: const pw.FixedColumnWidth(50), // Total Jam
            12: const pw.FixedColumnWidth(55), // Persentase
          },
          children: [
            // Header row
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF4472C4)),
              children: [
                _buildPDFTableCell('ID\nKaryawan',
                    bold: true, centered: true, white: true),
                _buildPDFTableCell('Nama Karyawan',
                    bold: true, centered: true, white: true),
                _buildPDFTableCell('Role', bold: true, centered: true, white: true),
                _buildPDFTableCell('Total\nHari Kerja',
                    bold: true, centered: true, white: true),
                _buildPDFTableCell('Hadir', bold: true, centered: true, white: true),
                _buildPDFTableCell('Cuti', bold: true, centered: true, white: true),
                _buildPDFTableCell('Sakit', bold: true, centered: true, white: true),
                _buildPDFTableCell('Tidak\nHadir',
                    bold: true, centered: true, white: true),
                _buildPDFTableCell('Terlambat\n(Kali)',
                    bold: true, centered: true, white: true),
                _buildPDFTableCell('Jam\nReguler',
                    bold: true, centered: true, white: true),
                _buildPDFTableCell('Jam\nLembur',
                    bold: true, centered: true, white: true),
                _buildPDFTableCell('Total\nJam',
                    bold: true, centered: true, white: true),
                _buildPDFTableCell('Persentase\n(Target 160h)',
                    bold: true, centered: true, white: true),
              ],
            ),
            // Data rows
            ...report.employeeData.map((data) {
              return pw.TableRow(
                children: [
                  _buildPDFTableCell(data.employeeId, centered: true),
                  _buildPDFTableCell(data.employeeName),
                  _buildPDFTableCell(
                      data.role == 'admin' ? 'Administrator' : 'Karyawan'),
                  _buildPDFTableCell(report.statistics.totalWorkingDays.toString(),
                      centered: true),
                  _buildPDFTableCell(data.totalPresent.toString(), centered: true),
                  _buildPDFTableCell(data.leave.toString(), centered: true),
                  _buildPDFTableCell(data.sick.toString(), centered: true),
                  _buildPDFTableCell(data.absent.toString(), centered: true),
                  _buildPDFTableCell(data.late.toString(), centered: true),
                  _buildPDFTableCell('${data.totalRegularHours.toStringAsFixed(1)}h', centered: true),
                  _buildPDFTableCell('${data.totalOvertimeHours.toStringAsFixed(1)}h', centered: true),
                  _buildPDFTableCell('${data.totalHours.toStringAsFixed(1)}h', centered: true),
                  _buildPDFTableCell(
                      '${data.attendancePercentage.toStringAsFixed(1)}%',
                      centered: true),
                ],
              );
            }),
            // Total row
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                _buildPDFTableCell('Total', bold: true, centered: true),
                _buildPDFTableCell('--', bold: true, centered: true),
                _buildPDFTableCell('--', bold: true, centered: true),
                _buildPDFTableCell('--', bold: true, centered: true),
                _buildPDFTableCell(
                    report.employeeData
                        .fold<int>(0, (sum, e) => sum + e.totalPresent)
                        .toString(),
                    bold: true,
                    centered: true),
                _buildPDFTableCell(
                    report.employeeData
                        .fold<int>(0, (sum, e) => sum + e.leave)
                        .toString(),
                    bold: true,
                    centered: true),
                _buildPDFTableCell(
                    report.employeeData
                        .fold<int>(0, (sum, e) => sum + e.sick)
                        .toString(),
                    bold: true,
                    centered: true),
                _buildPDFTableCell(
                    report.employeeData
                        .fold<int>(0, (sum, e) => sum + e.absent)
                        .toString(),
                    bold: true,
                    centered: true),
                _buildPDFTableCell(
                    report.employeeData
                        .fold<int>(0, (sum, e) => sum + e.late)
                        .toString(),
                    bold: true,
                    centered: true),
                _buildPDFTableCell(
                    '${report.employeeData.fold<double>(0, (sum, e) => sum + e.totalRegularHours).toStringAsFixed(1)}h',
                    bold: true,
                    centered: true),
                _buildPDFTableCell(
                    '${report.employeeData.fold<double>(0, (sum, e) => sum + e.totalOvertimeHours).toStringAsFixed(1)}h',
                    bold: true,
                    centered: true),
                _buildPDFTableCell(
                    '${report.employeeData.fold<double>(0, (sum, e) => sum + e.totalHours).toStringAsFixed(1)}h',
                    bold: true,
                    centered: true),
                _buildPDFTableCell(
                    report.employeeData.isNotEmpty
                        ? '${(report.employeeData.fold<double>(0, (sum, e) => sum + e.attendancePercentage) / report.employeeData.length).toStringAsFixed(1)}%'
                        : '0.0%',
                    bold: true,
                    centered: true),
              ],
            ),
          ],
        ),
      ],
    ),
  );

  // Save or print PDF
  final pdfFilename = 'laporan_absen_bulan_${report.month.toLowerCase()}_${report.year}.pdf';
  print('📄 PDF filename: $pdfFilename');
  
  if (kIsWeb) {
    // For web platform, use direct download instead of print dialog
    final bytes = await pdf.save();
    final blob = html.Blob([bytes], 'application/pdf');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', pdfFilename)
      ..click();
    html.Url.revokeObjectUrl(url);
    print('📄 PDF downloaded: $pdfFilename');
    return null;
  } else {
    // For mobile/desktop platform - simpan ke Downloads/Laporan Absen
    try {
      final bytes = await pdf.save();
      
      // Coba menggunakan folder Downloads terlebih dahulu
      Directory? directory;
      
      if (Platform.isAndroid) {
        // Untuk Android, gunakan /storage/emulated/0/Download/Laporan Absen
        directory = Directory('/storage/emulated/0/Download/Laporan Absen');
        
        // Jika folder belum ada, buat folder
        if (!await directory.exists()) {
          await directory.create(recursive: true);
          print('📁 Created folder: ${directory.path}');
        }
      } else if (Platform.isIOS) {
        // Untuk iOS, gunakan Documents directory
        final docDir = await getApplicationDocumentsDirectory();
        directory = Directory('${docDir.path}/Laporan Absen');
        
        if (!await directory.exists()) {
          await directory.create(recursive: true);
          print('📁 Created folder: ${directory.path}');
        }
      } else {
        // Fallback untuk platform lain
        final docDir = await getApplicationDocumentsDirectory();
        directory = Directory('${docDir.path}/Laporan Absen');
        
        if (!await directory.exists()) {
          await directory.create(recursive: true);
        }
      }
      
      // Simpan file ke folder
      final file = File('${directory.path}/$pdfFilename');
      await file.writeAsBytes(bytes);
      
      print('✅ PDF saved to: ${file.path}');
      print('📂 File location: ${file.path}');
      
      // Return path untuk ditampilkan ke user
      return file.path;
    } catch (e) {
      print('❌ Error saving PDF: $e');
      
      // Fallback: simpan ke application documents directory
      final bytes = await pdf.save();
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/$pdfFilename');
      await file.writeAsBytes(bytes);
      
      print('⚠️ PDF saved to fallback location: ${file.path}');
      return file.path;
    }
  }
}

pw.Widget _buildPDFTableCell(String text,
    {bool bold = false, bool centered = false, bool white = false}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.all(4),
    child: pw.Text(
      text,
      style: pw.TextStyle(
        fontSize: 8,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: white ? PdfColors.white : PdfColors.black,
      ),
      textAlign: centered ? pw.TextAlign.center : pw.TextAlign.left,
    ),
  );
}

// ==================== EXCEL EXPORT ====================

Future<String?> exportToExcel(MonthlyAttendanceReport report) async {
  final excel = Excel.createExcel();
  final sheet = excel['Laporan Kehadiran'];

  // Remove default sheet
  excel.delete('Sheet1');

  // Styling
  final titleStyle = CellStyle(
    fontFamily: getFontFamily(FontFamily.Calibri),
    bold: true,
    fontSize: 14,
    horizontalAlign: HorizontalAlign.Left,
  );

  final subtitleStyle = CellStyle(
    fontFamily: getFontFamily(FontFamily.Calibri),
    fontSize: 10,
    horizontalAlign: HorizontalAlign.Left,
  );

  final headerStyle = CellStyle(
    fontFamily: getFontFamily(FontFamily.Calibri),
    bold: true,
    fontSize: 11,
    horizontalAlign: HorizontalAlign.Center,
    verticalAlign: VerticalAlign.Center,
    backgroundColorHex: ExcelColor.fromHexString('#4472C4'),
    fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
  );

  final dataStyle = CellStyle(
    fontFamily: getFontFamily(FontFamily.Calibri),
    fontSize: 10,
    horizontalAlign: HorizontalAlign.Left,
  );

  final centeredStyle = CellStyle(
    fontFamily: getFontFamily(FontFamily.Calibri),
    fontSize: 10,
    horizontalAlign: HorizontalAlign.Center,
  );

  final totalStyle = CellStyle(
    fontFamily: getFontFamily(FontFamily.Calibri),
    bold: true,
    fontSize: 10,
    horizontalAlign: HorizontalAlign.Center,
  );

  int currentRow = 0;

  // Title
  var titleCell = sheet.cell(CellIndex.indexByColumnRow(
    columnIndex: 0,
    rowIndex: currentRow,
  ));
  titleCell.value = TextCellValue('LAPORAN REKAPITULASI KEHADIRAN KARYAWAN');
  titleCell.cellStyle = titleStyle;
  currentRow++;

  // Subtitle
  var subtitleCell = sheet.cell(CellIndex.indexByColumnRow(
    columnIndex: 0,
    rowIndex: currentRow,
  ));
  subtitleCell.value = TextCellValue(
      'Periode: ${report.month} ${report.year} | Format: Ekspor Sistem Absen\'aja');
  subtitleCell.cellStyle = subtitleStyle;
  currentRow += 2; // Empty row

  // Table headers
  final headers = [
    'ID Karyawan',
    'Nama Karyawan',
    'Role',
    'Total Hari Kerja',
    'Hadir',
    'Cuti',
    'Sakit',
    'Tidak Hadir',
    'Terlambat (Kali)',
    'Jam Reguler',
    'Jam Lembur',
    'Total Jam',
    'Persentase (Target 160h)',
  ];

  for (var i = 0; i < headers.length; i++) {
    var cell = sheet.cell(CellIndex.indexByColumnRow(
      columnIndex: i,
      rowIndex: currentRow,
    ));
    cell.value = TextCellValue(headers[i]);
    cell.cellStyle = headerStyle;
  }
  currentRow++;

  // Table data
  for (var data in report.employeeData) {
    final rowData = [
      data.employeeId,
      data.employeeName,
      data.role == 'admin' ? 'Administrator' : 'Karyawan',
      report.statistics.totalWorkingDays.toString(),
      data.totalPresent.toString(),
      data.leave.toString(),
      data.sick.toString(),
      data.absent.toString(),
      data.late.toString(),
      '${data.totalRegularHours.toStringAsFixed(1)} h',
      '${data.totalOvertimeHours.toStringAsFixed(1)} h',
      '${data.totalHours.toStringAsFixed(1)} h',
      '${data.attendancePercentage.toStringAsFixed(1)}%',
    ];

    for (var j = 0; j < rowData.length; j++) {
      var cell = sheet.cell(CellIndex.indexByColumnRow(
        columnIndex: j,
        rowIndex: currentRow,
      ));
      cell.value = TextCellValue(rowData[j]);
      cell.cellStyle = j <= 2 ? dataStyle : centeredStyle;
    }
    currentRow++;
  }

  // Total row
  var totalLabelCell = sheet.cell(CellIndex.indexByColumnRow(
    columnIndex: 0,
    rowIndex: currentRow,
  ));
  totalLabelCell.value = TextCellValue('Total / Rata-rata');
  totalLabelCell.cellStyle = totalStyle;

  // Calculate totals
  final totalHadir = report.employeeData.fold<int>(0, (sum, e) => sum + e.totalPresent);
  final totalCuti = report.employeeData.fold<int>(0, (sum, e) => sum + e.leave);
  final totalSakit = report.employeeData.fold<int>(0, (sum, e) => sum + e.sick);
  final totalAbsent = report.employeeData.fold<int>(0, (sum, e) => sum + e.absent);
  final totalLate = report.employeeData.fold<int>(0, (sum, e) => sum + e.late);
  final totalRegularHours = report.employeeData.fold<double>(0, (sum, e) => sum + e.totalRegularHours);
  final totalOvertimeHours = report.employeeData.fold<double>(0, (sum, e) => sum + e.totalOvertimeHours);
  final totalHours = report.employeeData.fold<double>(0, (sum, e) => sum + e.totalHours);
  final avgPercentage = report.employeeData.isNotEmpty
      ? report.employeeData.fold<double>(0, (sum, e) => sum + e.attendancePercentage) /
          report.employeeData.length
      : 0.0;

  // Skip ID, Name, Role columns for totals
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: currentRow)).value =
      TextCellValue('--');
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: currentRow)).cellStyle =
      totalStyle;

  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: currentRow)).value =
      TextCellValue('--');
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: currentRow)).cellStyle =
      totalStyle;

  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: currentRow)).value =
      TextCellValue('--');
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: currentRow)).cellStyle =
      totalStyle;

  // Totals
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow)).value =
      TextCellValue(totalHadir.toString());
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow)).cellStyle =
      totalStyle;

  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: currentRow)).value =
      TextCellValue(totalCuti.toString());
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: currentRow)).cellStyle =
      totalStyle;

  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: currentRow)).value =
      TextCellValue(totalSakit.toString());
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: currentRow)).cellStyle =
      totalStyle;

  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: currentRow)).value =
      TextCellValue(totalAbsent.toString());
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: currentRow)).cellStyle =
      totalStyle;

  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: currentRow)).value =
      TextCellValue(totalLate.toString());
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: currentRow)).cellStyle =
      totalStyle;

  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: currentRow)).value =
      TextCellValue('${totalRegularHours.toStringAsFixed(1)} h');
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: currentRow)).cellStyle =
      totalStyle;

  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 10, rowIndex: currentRow)).value =
      TextCellValue('${totalOvertimeHours.toStringAsFixed(1)} h');
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 10, rowIndex: currentRow)).cellStyle =
      totalStyle;

  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 11, rowIndex: currentRow)).value =
      TextCellValue('${totalHours.toStringAsFixed(1)} h');
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 11, rowIndex: currentRow)).cellStyle =
      totalStyle;

  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 12, rowIndex: currentRow)).value =
      TextCellValue('${avgPercentage.toStringAsFixed(1)}%');
  sheet.cell(CellIndex.indexByColumnRow(columnIndex: 12, rowIndex: currentRow)).cellStyle =
      totalStyle;

  // Column widths
  sheet.setColumnWidth(0, 12); // ID
  sheet.setColumnWidth(1, 20); // Nama
  sheet.setColumnWidth(2, 15); // Role
  sheet.setColumnWidth(3, 15); // Total Hari Kerja
  sheet.setColumnWidth(4, 10); // Hadir
  sheet.setColumnWidth(5, 10); // Cuti
  sheet.setColumnWidth(6, 10); // Sakit
  sheet.setColumnWidth(7, 12); // Tidak Hadir
  sheet.setColumnWidth(8, 16); // Terlambat
  sheet.setColumnWidth(9, 12); // Jam Reguler
  sheet.setColumnWidth(10, 12); // Jam Lembur
  sheet.setColumnWidth(11, 12); // Total Jam
  sheet.setColumnWidth(12, 22); // Persentase

  // Save file
  final filename = 'laporan_absen_bulan_${report.month.toLowerCase()}_${report.year}.xlsx';
  print('📊 Excel filename: $filename');
  
  // Encode Excel to bytes manually (jangan gunakan excel.save() karena akan auto-download file default)
  final bytes = excel.encode();

  if (kIsWeb) {
    // For web platform
    final blob = html.Blob([bytes],
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', filename)
      ..click();
    html.Url.revokeObjectUrl(url);
    
    print('✅ Excel downloaded: $filename');
    return null;
  } else {
    // For mobile/desktop platform - simpan ke Downloads/Laporan Absen
    try {
      // Coba menggunakan folder Downloads terlebih dahulu
      Directory? directory;
      
      if (Platform.isAndroid) {
        // Untuk Android, gunakan /storage/emulated/0/Download/Laporan Absen
        directory = Directory('/storage/emulated/0/Download/Laporan Absen');
        
        // Jika folder belum ada, buat folder
        if (!await directory.exists()) {
          await directory.create(recursive: true);
          print('📁 Created folder: ${directory.path}');
        }
      } else if (Platform.isIOS) {
        // Untuk iOS, gunakan Documents directory
        final docDir = await getApplicationDocumentsDirectory();
        directory = Directory('${docDir.path}/Laporan Absen');
        
        if (!await directory.exists()) {
          await directory.create(recursive: true);
          print('📁 Created folder: ${directory.path}');
        }
      } else {
        // Fallback untuk platform lain
        final docDir = await getApplicationDocumentsDirectory();
        directory = Directory('${docDir.path}/Laporan Absen');
        
        if (!await directory.exists()) {
          await directory.create(recursive: true);
        }
      }
      
      // Simpan file ke folder
      final file = File('${directory.path}/$filename');
      await file.writeAsBytes(bytes!);
      
      print('✅ Excel saved to: ${file.path}');
      print('📂 File location: ${file.path}');
      
      // Return path untuk ditampilkan ke user
      return file.path;
    } catch (e) {
      print('❌ Error saving Excel: $e');
      
      // Fallback: simpan ke application documents directory
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/$filename');
      await file.writeAsBytes(bytes!);
      
      print('⚠️ Excel saved to fallback location: ${file.path}');
      return file.path;
    }
  }
}
