/// Utility class untuk menghitung jam kerja dengan auto cut-off logic
class WorkHoursCalculator {
  // Konstanta jam kerja reguler
  static const int regularStartHour = 8;
  static const int regularEndHour = 17;
  static const int monthlyTargetHours = 160;

  /// Calculate daily work hours dengan auto cut-off logic
  /// 
  /// Parameters:
  /// - checkIn: Waktu check-in
  /// - checkOut: Waktu check-out
  /// - isOvertime: Apakah ini absensi lembur?
  /// 
  /// Returns: Total jam kerja (dalam decimal, e.g., 8.5 = 8 jam 30 menit)
  /// 
  /// Logic:
  /// - Jika isOvertime = true: hitung full duration tanpa cut-off
  /// - Jika isOvertime = false: auto cut-off di jam 17:00
  static double calculateDailyHours(
    DateTime checkIn,
    DateTime checkOut, {
    required bool isOvertime,
  }) {
    // Validasi: check-out harus setelah check-in
    if (checkOut.isBefore(checkIn)) {
      return 0.0;
    }

    if (isOvertime) {
      // Lembur: hitung seluruh durasi tanpa cut-off
      final duration = checkOut.difference(checkIn);
      return duration.inMinutes / 60.0;
    } else {
      // Non-lembur: terapkan auto cut-off jam 17:00
      DateTime effectiveCheckOut = checkOut;

      // Jika check-out > 17:00, potong menjadi 17:00
      final cutOffTime = DateTime(
        checkOut.year,
        checkOut.month,
        checkOut.day,
        regularEndHour,
        0,
        0,
      );

      if (checkOut.isAfter(cutOffTime)) {
        effectiveCheckOut = cutOffTime;
      }

      final duration = effectiveCheckOut.difference(checkIn);
      final hours = duration.inMinutes / 60.0;

      // Jam kerja tidak boleh negatif
      return hours < 0 ? 0.0 : hours;
    }
  }

  /// Calculate performance percentage berdasarkan total jam kerja bulanan
  /// 
  /// Formula: (totalHours / 160) × 100%
  /// 
  /// Parameters:
  /// - totalHours: Total jam kerja dalam 1 bulan
  /// 
  /// Returns: Persentase performa (bisa > 100% jika ada lembur)
  static double calculatePerformancePercentage(double totalHours) {
    return (totalHours / monthlyTargetHours) * 100;
  }

  /// Format hours ke string yang readable
  /// 
  /// Example: 8.5 -> "8.5 jam" atau "8 jam 30 menit"
  static String formatHours(double hours, {bool detailed = false}) {
    if (!detailed) {
      return '${hours.toStringAsFixed(1)} jam';
    }

    final wholeHours = hours.floor();
    final minutes = ((hours - wholeHours) * 60).round();

    if (minutes == 0) {
      return '$wholeHours jam';
    }

    return '$wholeHours jam $minutes menit';
  }

  /// Count working days in a month (exclude weekends)
  /// 
  /// Parameters:
  /// - year: Tahun
  /// - month: Bulan (1-12)
  /// 
  /// Returns: Jumlah hari kerja (Senin-Jumat)
  static int countWorkingDays(int year, int month) {
    final firstDay = DateTime(year, month, 1);
    final lastDay = DateTime(year, month + 1, 0); // Last day of month

    int workingDays = 0;
    for (var day = firstDay;
        day.isBefore(lastDay) || day.isAtSameMomentAs(lastDay);
        day = day.add(const Duration(days: 1))) {
      // Exclude Saturday (6) and Sunday (7)
      if (day.weekday != DateTime.saturday &&
          day.weekday != DateTime.sunday) {
        workingDays++;
      }
    }

    return workingDays;
  }

  /// Check if a date is a working day (Monday-Friday)
  static bool isWorkingDay(DateTime date) {
    return date.weekday != DateTime.saturday && date.weekday != DateTime.sunday;
  }

  /// Check if a date is weekend (Saturday or Sunday)
  static bool isWeekend(DateTime date) {
    return date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
  }
}
