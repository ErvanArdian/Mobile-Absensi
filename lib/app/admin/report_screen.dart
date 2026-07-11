import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'report_generator.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  DateTime _selectedDate = DateTime.now();
  bool _isGenerating = false;
  bool _isLoadingPreview = false;
  MonthlyAttendanceReport? _previewReport;

  @override
  void initState() {
    super.initState();
    _loadPreviewData();
  }

  Future<void> _loadPreviewData() async {
    print('🔍 Loading preview data for: ${DateFormat('MMMM yyyy', 'id_ID').format(_selectedDate)}');
    setState(() => _isLoadingPreview = true);
    try {
      final report = await generateMonthlyReport(_selectedDate);
      print('✅ Preview data loaded: ${report.employeeData.length} employees');
      print('   Total Present: ${report.statistics.totalPresent}');
      print('   Total Working Days: ${report.statistics.totalWorkingDays}');
      setState(() {
        _previewReport = report;
        _isLoadingPreview = false;
      });
    } catch (e, stackTrace) {
      print('❌ Error loading preview: $e');
      print('Stack trace: $stackTrace');
      setState(() => _isLoadingPreview = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading preview: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _selectMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)), // Allow future dates
      locale: const Locale('id', 'ID'),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Pilih Bulan',
      cancelText: 'Batal',
      confirmText: 'OK',
    );

    if (picked != null) {
      // Update selected date even if it's the same to force refresh
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, 1); // Set to first day of month
      });
      
      // Show loading message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Memuat data ${DateFormat('MMMM yyyy', 'id_ID').format(_selectedDate)}...'),
          duration: const Duration(seconds: 1),
          backgroundColor: const Color(0xFFE87A1E),
        ),
      );
      
      // Reload preview with new date
      await _loadPreviewData();
    }
  }

  Future<void> _generateAndExportPDF() async {
    if (_isGenerating) return;
    
    setState(() => _isGenerating = true);

    try {
      // Show loading message with selected month
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Generating PDF untuk ${DateFormat('MMMM yyyy', 'id_ID').format(_selectedDate)}...'),
          duration: const Duration(seconds: 2),
          backgroundColor: const Color(0xFFE87A1E),
        ),
      );

      // Generate report data for selected month
      final report = await generateMonthlyReport(_selectedDate);

      // Export to PDF
      final filePath = await exportToPDF(report);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('✅ Laporan PDF ${DateFormat('MMMM yyyy', 'id_ID').format(_selectedDate)} berhasil disimpan!'),
                if (filePath != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Lokasi: $filePath',
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal generate PDF: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  Future<void> _generateAndExportExcel() async {
    if (_isGenerating) return;
    
    setState(() => _isGenerating = true);

    try {
      // Show loading message with selected month
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Generating Excel untuk ${DateFormat('MMMM yyyy', 'id_ID').format(_selectedDate)}...'),
          duration: const Duration(seconds: 2),
          backgroundColor: const Color(0xFFE87A1E),
        ),
      );

      // Generate report data for selected month
      final report = await generateMonthlyReport(_selectedDate);

      // Export to Excel
      final filePath = await exportToExcel(report);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('✅ Laporan Excel ${DateFormat('MMMM yyyy', 'id_ID').format(_selectedDate)} berhasil disimpan!'),
                if (filePath != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Lokasi: $filePath',
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal generate Excel: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  void _generateReport() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pilih format export: PDF atau Excel di bawah'),
        backgroundColor: Color(0xFFE87A1E),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEBEBEB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFEBEBEB),
        foregroundColor: const Color(0xFFE87A1E),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFFE87A1E)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Laporan Kehadiran',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFFE87A1E),
          ),
        ),
        centerTitle: false,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Month Selection
          const Text(
            'Pilih Bulan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _selectMonth,
            child: Container(
              padding: const EdgeInsets.all(16),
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
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE87A1E).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.calendar_month,
                      color: Color(0xFFE87A1E),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('MMMM yyyy', 'id_ID').format(_selectedDate),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap untuk mengubah bulan',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down, color: Color(0xFFE87A1E)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Export Options (moved here, below month selection)
          const Text(
            'Export Laporan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildExportButton(
                  'PDF',
                  Icons.picture_as_pdf,
                  Colors.red,
                  _generateAndExportPDF,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildExportButton(
                  'Excel',
                  Icons.table_chart,
                  Colors.green,
                  _generateAndExportExcel,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Preview Report with Real Data
          const Text(
            'Preview Laporan Bulanan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          _isLoadingPreview
              ? Container(
                  padding: const EdgeInsets.all(40),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFFE87A1E),
                    ),
                  ),
                )
              : _previewReport == null
                  ? Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: Text('Tidak ada data untuk ditampilkan'),
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.all(20),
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Report Header
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE87A1E).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.description,
                                  color: Color(0xFFE87A1E),
                                  size: 32,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Laporan Kehadiran Bulanan',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      DateFormat('MMMM yyyy', 'id_ID').format(_selectedDate),
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          const Divider(),
                          const SizedBox(height: 20),

                          // Real Statistics from Database
                          _buildStatRow(
                              'Total Karyawan',
                              '${_previewReport!.statistics.totalEmployees}',
                              Icons.people,
                              Colors.blue),
                          const SizedBox(height: 12),
                          _buildStatRow(
                              'Hari Kerja',
                              '${_previewReport!.statistics.totalWorkingDays}',
                              Icons.calendar_today,
                              Colors.indigo),
                          const SizedBox(height: 12),
                          _buildStatRow(
                              'Total Hadir',
                              '${_previewReport!.statistics.totalPresent}',
                              Icons.check_circle,
                              Colors.green),
                          const SizedBox(height: 12),
                          _buildStatRow(
                              'Tidak Hadir',
                              '${_previewReport!.statistics.totalAbsent}',
                              Icons.cancel,
                              Colors.red),
                          const SizedBox(height: 12),
                          _buildStatRow(
                              'Izin/Cuti',
                              '${_previewReport!.statistics.totalLeave}',
                              Icons.event_busy,
                              Colors.orange),
                          const SizedBox(height: 12),
                          _buildStatRow(
                              'Terlambat',
                              '${_previewReport!.statistics.totalLate}',
                              Icons.access_time,
                              Colors.amber),
                          const SizedBox(height: 12),
                          _buildStatRow(
                              'Persentase Kehadiran',
                              '${_previewReport!.statistics.attendancePercentage.toStringAsFixed(1)}%',
                              Icons.analytics,
                              const Color(0xFFE87A1E)),
                          const SizedBox(height: 20),
                          const Divider(),
                          const SizedBox(height: 20),

                          // Employee count info
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.info_outline,
                                    color: Colors.blue.shade700, size: 20),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Data dari ${_previewReport!.employeeData.length} karyawan. Klik tombol Export PDF atau Excel untuk mengunduh laporan lengkap.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.blue.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildExportButton(
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: _isGenerating ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: _isGenerating ? Colors.grey.shade300 : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_isGenerating)
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: color,
                ),
              )
            else
              Icon(icon, color: color, size: 24),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _isGenerating ? Colors.grey.shade600 : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
