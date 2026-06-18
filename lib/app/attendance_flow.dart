import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import 'models.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({
    required this.employeeName,
    required this.type,
    super.key,
  });

  final String employeeName;
  final AttendanceType type;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final _noteController = TextEditingController();
  final _placeController = TextEditingController();
  final _mapController = MapController();

  bool _isLoadingLocation = true;
  String? _errorMessage;
  Position? _position;
  DateTime? _locationTimestamp;

  @override
  void initState() {
    super.initState();
    _getLocation();
  }

  @override
  void dispose() {
    _noteController.dispose();
    _placeController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _getLocation() async {
    setState(() {
      _isLoadingLocation = true;
      _errorMessage = null;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _errorMessage =
              'Layanan lokasi belum aktif. Aktifkan GPS lalu coba lagi.';
          _isLoadingLocation = false;
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          _errorMessage =
              'Izin lokasi ditolak. Aplikasi memerlukan akses lokasi untuk absensi.';
          _isLoadingLocation = false;
        });
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;

      setState(() {
        _position = position;
        _locationTimestamp = DateTime.now();
        _isLoadingLocation = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Gagal mengambil lokasi. Coba ulang beberapa saat lagi.';
        _isLoadingLocation = false;
      });
    }
  }

  void _submit() {
    if (_position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lokasi belum tersedia. Tunggu hingga peta dimuat.'),
        ),
      );
      return;
    }

    // Validasi: Nama Tempat wajib diisi
    if (_placeController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nama Tempat wajib diisi'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Validasi: Keterangan wajib diisi
    if (_noteController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Keterangan wajib diisi'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final note = '${_placeController.text.trim()} — ${_noteController.text.trim()}';

    Navigator.of(context).pop(
      AttendanceRecord(
        employeeName: widget.employeeName,
        type: widget.type,
        timestamp: _locationTimestamp ?? DateTime.now(),
        latitude: _position!.latitude,
        longitude: _position!.longitude,
        note: note,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCheckIn = widget.type == AttendanceType.checkIn;
    final title = isCheckIn ? 'Absen Masuk' : 'Absen Keluar';
    const accent = Color(0xFFE87A1E);
    final now = DateTime.now();
    final timeStr = DateFormat('HH : mm', 'id_ID').format(now);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFEBEBEB),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFFE87A1E)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Color(0xFFE87A1E),
            fontWeight: FontWeight.w800,
            fontSize: 20,
          ),
        ),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        children: [
          // --- Lokasi Label ---
          const Text(
            'Lokasi',
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 12),

          // --- Map Container ---
          Container(
            height: 200,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: _buildMapContent(),
          ),
          const SizedBox(height: 24),

          // --- Waktu Sekarang ---
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Waktu Sekarang ($timeStr)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: Colors.black87,
                    ),
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: accent.withValues(alpha: 0.7),
                  size: 28,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // --- Nama Tempat (Wajib) ---
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Text(
                    'Nama Tempat',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.black54,
                    ),
                  ),
                  SizedBox(width: 4),
                  Text(
                    '*',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.red,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.grey.shade300,
                    width: 1.5,
                  ),
                ),
                child: TextField(
                  controller: _placeController,
                  decoration: const InputDecoration(
                    hintText: 'Contoh: Kantor pusat, Kantor cabang Jakarta, dll.',
                    hintStyle: TextStyle(
                      color: Colors.black26,
                      fontWeight: FontWeight.w400,
                      fontSize: 13,
                    ),
                    border: InputBorder.none,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // --- Tambahkan Keterangan (Wajib) ---
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Text(
                    'Tambahkan Keterangan',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.black54,
                    ),
                  ),
                  SizedBox(width: 4),
                  Text(
                    '*',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.red,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.grey.shade300,
                    width: 1.5,
                  ),
                ),
                child: TextField(
                  controller: _noteController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: 'Contoh: Bekerja dari rumah, meeting dengan klien, dll.',
                    hintStyle: TextStyle(
                      color: Colors.black26,
                      fontWeight: FontWeight.w400,
                      fontSize: 13,
                    ),
                    border: InputBorder.none,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),

          // --- Submit Button ---
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              child: const Text('Submit'),
            ),
          ),
          const SizedBox(height: 24),

          // --- Error message ---
          if (_errorMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: Colors.red.shade700, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                          color: Colors.red.shade700, fontSize: 13),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: _getLocation,
                    color: Colors.red.shade700,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMapContent() {
    if (_isLoadingLocation) {
      return Container(
        color: Colors.grey.shade200,
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFFE87A1E)),
              SizedBox(height: 12),
              Text(
                'Mengambil lokasi...',
                style: TextStyle(
                  color: Colors.black54,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_position == null) {
      return Container(
        color: Colors.grey.shade200,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.location_off, size: 40, color: Colors.grey.shade500),
              const SizedBox(height: 8),
              Text(
                'Lokasi tidak tersedia',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _getLocation,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Coba Ulang'),
              ),
            ],
          ),
        ),
      );
    }

    final userLatLng = LatLng(_position!.latitude, _position!.longitude);

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: userLatLng,
            initialZoom: 16,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.absensi.mobile',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: userLatLng,
                  width: 40,
                  height: 40,
                  child: const _LocationPin(),
                ),
              ],
            ),
          ],
        ),
        // Re-center button
        Positioned(
          bottom: 8,
          right: 8,
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            elevation: 2,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                _mapController.move(userLatLng, 16);
              },
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.my_location, size: 20, color: Color(0xFFE87A1E)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Animated location pin marker
class _LocationPin extends StatelessWidget {
  const _LocationPin();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Outer pulsing circle
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFE87A1E).withValues(alpha: 0.15),
          ),
        ),
        // Inner solid circle
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFE87A1E),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class LeaveRequestScreen extends StatefulWidget {
  const LeaveRequestScreen({required this.employeeName, super.key});

  final String employeeName;

  @override
  State<LeaveRequestScreen> createState() => _LeaveRequestScreenState();
}

class _LeaveRequestScreenState extends State<LeaveRequestScreen> {
  final _reasonController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  LeaveType _selectedType = LeaveType.sick;
  DateTime? _leaveStart;
  DateTime? _leaveEnd;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initialDate = isStart
        ? (_leaveStart ?? DateTime.now())
        : (_leaveEnd ?? _leaveStart ?? DateTime.now());

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      locale: const Locale('id', 'ID'),
    );

    if (pickedDate == null) {
      return;
    }

    setState(() {
      if (isStart) {
        _leaveStart = pickedDate;
        if (_leaveEnd != null && _leaveEnd!.isBefore(pickedDate)) {
          _leaveEnd = pickedDate;
        }
      } else {
        _leaveEnd = pickedDate;
      }
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedType == LeaveType.vacation) {
      if (_leaveStart == null || _leaveEnd == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Pilih tanggal mulai dan tanggal selesai cuti')),
        );
        return;
      }

      if (_leaveEnd!.isBefore(_leaveStart!)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('Tanggal selesai tidak boleh sebelum tanggal mulai')),
        );
        return;
      }
    }

    Navigator.of(context).pop(
      LeaveRequest(
        id: 0, // Temporary ID, will be assigned by database
        employeeName: widget.employeeName,
        type: _selectedType,
        reason: _reasonController.text.trim(),
        submittedAt: DateTime.now(),
        startDate:
            _selectedType == LeaveType.sick ? DateTime.now() : _leaveStart!,
        status: 'pending', // Default status for new request
        endDate: _selectedType == LeaveType.sick ? null : _leaveEnd,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSick = _selectedType == LeaveType.sick;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFEBEBEB),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFFE87A1E)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Izin Sakit / Cuti',
          style: TextStyle(
            color: Color(0xFFE87A1E),
            fontWeight: FontWeight.w800,
            fontSize: 20,
          ),
        ),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Jenis Pengajuan',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        const SizedBox(height: 16),
                        SegmentedButton<LeaveType>(
                          segments: const [
                            ButtonSegment<LeaveType>(
                              value: LeaveType.sick,
                              label: Text('Izin Sakit'),
                              icon: Icon(Icons.healing_outlined),
                            ),
                            ButtonSegment<LeaveType>(
                              value: LeaveType.vacation,
                              label: Text('Cuti'),
                              icon: Icon(Icons.beach_access_outlined),
                            ),
                          ],
                          selected: <LeaveType>{_selectedType},
                          onSelectionChanged: (selection) {
                            setState(() {
                              _selectedType = selection.first;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        Text(
                          isSick
                              ? 'Izin sakit bisa diajukan saat itu juga untuk hari ini.'
                              : 'Pengajuan cuti wajib menentukan tanggal mulai dan selesai.',
                          style: TextStyle(color: Colors.blueGrey.shade700),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSick ? 'Izin Sakit Hari Ini' : 'Detail Cuti',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        const SizedBox(height: 16),
                        if (isSick)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4A261).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              'Tanggal izin sakit: ${DateFormat('EEEE, dd MMMM yyyy', 'id_ID').format(DateTime.now())}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          )
                        else
                          Column(
                            children: [
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () => _pickDate(isStart: true),
                                  icon: const Icon(Icons.date_range_outlined),
                                  label: Text(
                                    _leaveStart == null
                                        ? 'Pilih tanggal mulai cuti'
                                        : 'Mulai: ${DateFormat('dd MMM yyyy', 'id_ID').format(_leaveStart!)}',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () => _pickDate(isStart: false),
                                  icon: const Icon(
                                      Icons.event_available_outlined),
                                  label: Text(
                                    _leaveEnd == null
                                        ? 'Pilih tanggal selesai cuti'
                                        : 'Selesai: ${DateFormat('dd MMM yyyy', 'id_ID').format(_leaveEnd!)}',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _reasonController,
                          maxLines: 4,
                          decoration: InputDecoration(
                            labelText: isSick
                                ? 'Keluhan / alasan sakit'
                                : 'Alasan cuti',
                            alignLabelWithHint: true,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Alasan wajib diisi';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.send_outlined),
                    label: Text(isSick ? 'Kirim Izin Sakit' : 'Ajukan Cuti'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF4A261),
                      padding: const EdgeInsets.symmetric(vertical: 18),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
