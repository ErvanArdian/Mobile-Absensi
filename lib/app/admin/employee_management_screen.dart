import 'package:flutter/material.dart';

class EmployeeManagementScreen extends StatelessWidget {
  const EmployeeManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFE87A1E),
        foregroundColor: Colors.white,
        title: const Text('Manajemen Karyawan'),
      ),
      body: const Center(
        child: Text('Fitur Manajemen Karyawan\n(Coming Soon)'),
      ),
    );
  }
}
