import 'package:supabase_flutter/supabase_flutter.dart';
import '../models.dart';

/// Result dari overtime authorization check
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

/// Utility class untuk validasi overtime authorization
class OvertimeValidator {
  /// Check apakah karyawan memiliki overtime yang approved untuk timestamp tertentu
  /// 
  /// Parameters:
  /// - employeeName: Nama karyawan
  /// - timestamp: Waktu absensi (check-in atau check-out)
  /// 
  /// Returns: OvertimeAuthResult dengan status authorized dan overtime_request_id
  static Future<OvertimeAuthResult> checkOvertimeAuthorization(
    String employeeName,
    DateTime timestamp,
  ) async {
    try {
      final date = DateTime(timestamp.year, timestamp.month, timestamp.day);

      // Query overtime requests yang approved untuk tanggal ini
      final response = await Supabase.instance.client
          .from('overtime_requests')
          .select()
          .eq('employee_name', employeeName)
          .eq('status', 'approved_by_employee')
          .eq('date', date.toIso8601String().split('T')[0]);

      final overtimeRequests = (response as List)
          .map((json) => OvertimeRequest.fromJson(json))
          .toList();

      if (overtimeRequests.isEmpty) {
        return OvertimeAuthResult(
          authorized: false,
          message: 'Tidak ada lembur yang disetujui untuk tanggal ini',
        );
      }

      // Check apakah timestamp berada dalam time range overtime
      // Toleransi: 15 menit sebelum start, 30 menit setelah end
      for (final request in overtimeRequests) {
        final startTimeParts = request.startTime.split(':');
        final endTimeParts = request.endTime.split(':');

        final startHour = int.parse(startTimeParts[0]);
        final startMinute = int.parse(startTimeParts[1]);
        final endHour = int.parse(endTimeParts[0]);
        final endMinute = int.parse(endTimeParts[1]);

        final requestStartTime = DateTime(
          date.year,
          date.month,
          date.day,
          startHour,
          startMinute,
        );

        final requestEndTime = DateTime(
          date.year,
          date.month,
          date.day,
          endHour,
          endMinute,
        );

        // Toleransi window
        final allowedStartTime =
            requestStartTime.subtract(const Duration(minutes: 15));
        final allowedEndTime =
            requestEndTime.add(const Duration(minutes: 30));

        // Check if timestamp is within allowed window
        if (timestamp.isAfter(allowedStartTime) &&
            timestamp.isBefore(allowedEndTime)) {
          return OvertimeAuthResult(
            authorized: true,
            overtimeRequestId: request.id,
            message: 'Lembur diotorisasi',
          );
        }
      }

      // Ada overtime request tapi timestamp di luar range
      return OvertimeAuthResult(
        authorized: false,
        message:
            'Ada permintaan lembur tapi waktu absensi di luar jam yang disetujui',
      );
    } catch (e) {
      return OvertimeAuthResult(
        authorized: false,
        message: 'Error checking overtime: $e',
      );
    }
  }

  /// Check if employee has any approved overtime for today
  static Future<bool> hasApprovedOvertimeToday(String employeeName) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      final response = await Supabase.instance.client
          .from('overtime_requests')
          .select('id')
          .eq('employee_name', employeeName)
          .eq('status', 'approved_by_employee')
          .eq('date', today.toIso8601String().split('T')[0])
          .limit(1);

      return (response as List).isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// Get count of pending overtime requests for employee
  static Future<int> getPendingOvertimeCount(String employeeName) async {
    try {
      final response = await Supabase.instance.client
          .from('overtime_requests')
          .select('id')
          .eq('employee_name', employeeName)
          .eq('status', 'pending');

      return (response as List).length;
    } catch (e) {
      return 0;
    }
  }
}
