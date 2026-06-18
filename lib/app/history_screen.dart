import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'models.dart';

class AttendanceHistoryScreen extends StatefulWidget {
  const AttendanceHistoryScreen({
    required this.employeeName,
    required this.attendanceHistory,
    super.key,
  });

  final String employeeName;
  final List<AttendanceRecord> attendanceHistory;

  @override
  State<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  DateTime _selectedMonth = DateTime.now();

  void _previousMonth() {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month - 1,
      );
    });
  }

  void _nextMonth() {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + 1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEBEBEB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFEBEBEB),
        foregroundColor: const Color(0xFFE87A1E),
        title: const Text(
          'Riwayat Absensi',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFFE87A1E),
          ),
        ),
        centerTitle: false,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          // Month Selector
          Container(
            color: const Color(0xFFEBEBEB),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left, color: Color(0xFFE87A1E)),
                  onPressed: _previousMonth,
                ),
                Text(
                  DateFormat('MMMM yyyy', 'id_ID').format(_selectedMonth),
                  style: const TextStyle(
                    color: Color(0xFFE87A1E),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right, color: Color(0xFFE87A1E)),
                  onPressed: _nextMonth,
                ),
              ],
            ),
          ),
          // Calendar
          Expanded(
            child: _buildCalendar(),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar() {
    final firstDayOfMonth = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    final lastDayOfMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);
    final daysInMonth = lastDayOfMonth.day;
    
    int firstWeekday = firstDayOfMonth.weekday;
    if (firstWeekday == 7) {
      firstWeekday = 0;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    _buildDayHeader('Min', isWeekend: true),
                    _buildDayHeader('Sen'),
                    _buildDayHeader('Sel'),
                    _buildDayHeader('Rab'),
                    _buildDayHeader('Kam'),
                    _buildDayHeader('Jum'),
                    _buildDayHeader('Sab', isWeekend: true),
                  ],
                ),
                const SizedBox(height: 12),
                _buildDateGrid(daysInMonth, firstWeekday),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildLegend(),
        ],
      ),
    );
  }

  Widget _buildDayHeader(String day, {bool isWeekend = false}) {
    return Expanded(
      child: Center(
        child: Text(
          day,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12,
            color: isWeekend ? Colors.red : Colors.black87,
          ),
        ),
      ),
    );
  }

  Widget _buildDateGrid(int daysInMonth, int firstWeekday) {
    final List<Widget> dateWidgets = [];

    for (int i = 0; i < firstWeekday; i++) {
      dateWidgets.add(Container(width: 40, height: 40));
    }

    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(_selectedMonth.year, _selectedMonth.month, day);
      int weekday = date.weekday;
      if (weekday == 7) weekday = 0;
      final isWeekend = weekday == 0 || weekday == 6;
      dateWidgets.add(_buildDateCell(day, date, isWeekend));
    }

    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1,
      children: dateWidgets,
    );
  }

  Widget _buildDateCell(int day, DateTime date, bool isWeekend) {
    final status = _getAttendanceStatus(date);
    Color bgColor = Colors.grey.shade100;
    Color textColor = isWeekend ? Colors.red : Colors.black87;
    String statusIcon = '';

    if (isWeekend) {
      bgColor = Colors.red.shade50;
      statusIcon = '🏖️';
    } else {
      switch (status) {
        case AttendanceStatus.present:
          bgColor = Colors.green.shade50;
          statusIcon = '✓';
          textColor = Colors.green.shade700;
          break;
        case AttendanceStatus.absent:
          if (date.isBefore(DateTime.now())) {
            bgColor = Colors.red.shade50;
            statusIcon = '✗';
            textColor = Colors.red.shade700;
          }
          break;
        case AttendanceStatus.future:
          bgColor = Colors.grey.shade50;
          break;
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: date.day == DateTime.now().day &&
                  date.month == DateTime.now().month &&
                  date.year == DateTime.now().year
              ? const Color(0xFFE87A1E)
              : Colors.transparent,
          width: 2,
        ),
      ),
      child: Stack(
        children: [
          Center(
            child: Text(
              '$day',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: textColor,
              ),
            ),
          ),
          if (statusIcon.isNotEmpty)
            Positioned(
              top: 2,
              right: 2,
              child: Text(statusIcon, style: const TextStyle(fontSize: 10)),
            ),
        ],
      ),
    );
  }

  AttendanceStatus _getAttendanceStatus(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final checkDate = DateTime(date.year, date.month, date.day);

    if (checkDate.isAfter(today)) return AttendanceStatus.future;

    for (final attendance in widget.attendanceHistory) {
      final attendanceDate = DateTime(
        attendance.timestamp.year,
        attendance.timestamp.month,
        attendance.timestamp.day,
      );
      if (attendanceDate.isAtSameMomentAs(checkDate)) {
        return AttendanceStatus.present;
      }
    }

    return AttendanceStatus.absent;
  }

  Widget _buildLegend() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Keterangan:',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 12),
          _buildLegendItem(Colors.green.shade50, '✓', 'Hadir'),
          const SizedBox(height: 8),
          _buildLegendItem(Colors.red.shade50, '✗', 'Tidak Hadir'),
          const SizedBox(height: 8),
          _buildLegendItem(Colors.red.shade50, '🏖️', 'Libur (Sabtu/Minggu)'),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String icon, String label) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: Text(icon, style: const TextStyle(fontSize: 12)),
          ),
        ),
        const SizedBox(width: 12),
        Text(label, style: const TextStyle(fontSize: 13)),
      ],
    );
  }
}

enum AttendanceStatus {
  present,
  absent,
  future,
}
