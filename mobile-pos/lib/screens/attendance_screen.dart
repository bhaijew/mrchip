import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/pos_models.dart';
import '../services/pos_store.dart';
import '../theme/app_theme.dart';

class AttendanceScreen extends StatefulWidget {
  final PosStore store;
  const AttendanceScreen({super.key, required this.store});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final DateTime _selectedDate = DateTime.now();

  String get _dateKey => DateFormat('yyyy-MM-dd').format(_selectedDate);

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'S';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String _calcDuration(String checkInStr, [String? checkOutStr]) {
    try {
      final fmt = DateFormat('hh:mm a');
      final inDt = fmt.parse(checkInStr);
      final outDt = (checkOutStr != null && checkOutStr.trim().isNotEmpty)
          ? fmt.parse(checkOutStr)
          : fmt.parse(fmt.format(DateTime.now()));
      var diff = outDt.difference(inDt);
      if (diff.isNegative) diff += const Duration(hours: 24);
      final h = diff.inHours;
      final m = diff.inMinutes.remainder(60);
      return '${h}h ${m}m';
    } catch (_) {
      return '--';
    }
  }

  bool _isLocked(AttendanceModel? log) {
    if (log == null) return false;
    return log.status == 'absent' || log.checkOut.trim().isNotEmpty;
  }

  Future<void> _handleEmployeeTap(EmployeeModel emp, AttendanceModel? existing) async {
    if (_isLocked(existing)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${emp.name}: Attendance is saved & locked. Cannot be changed.')),
      );
      return;
    }

    // Case 2: Already Checked In -> Open Check-Out Dialog with auto time & auto duration!
    if (existing != null && existing.checkIn.trim().isNotEmpty) {
      final nowTime = DateFormat('hh:mm a').format(DateTime.now());
      final duration = _calcDuration(existing.checkIn, nowTime);
      bool saving = false;

      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModal) => AlertDialog(
            title: Text('Check-Out: ${emp.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _infoRow('Check-In (Auto)', existing.checkIn),
                const SizedBox(height: 8),
                _infoRow('Check-Out (Auto)', nowTime),
                const SizedBox(height: 8),
                _infoRow('Total Duty Time', duration, highlight: true),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warningContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.lock_outline, size: 16, color: AppColors.onWarningContainer),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Save karne ke baad attendance lock ho jayegi aur change nahi ho sakegi.',
                          style: TextStyle(fontSize: 11, color: AppColors.onWarningContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                onPressed: saving
                    ? null
                    : () async {
                        setModal(() => saving = true);
                        final err = await widget.store.markAttendance(
                          employeeId: emp.id,
                          attDate: _dateKey,
                          status: existing.status,
                          checkIn: existing.checkIn,
                          checkOut: nowTime,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (err != null && mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                        }
                      },
                icon: const Icon(Icons.save_rounded, size: 18),
                label: Text(saving ? 'Saving...' : 'Save Check-Out'),
              ),
            ],
          ),
        ),
      );
      return;
    }

    // Case 1: Not yet marked -> Open Check-In Dialog with Auto Check-In Time
    String status = 'present';
    final autoIn = DateFormat('hh:mm a').format(DateTime.now());
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: Text('Check-In: ${emp.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'present', label: Text('Present')),
                  ButtonSegment(value: 'late', label: Text('Late')),
                  ButtonSegment(value: 'absent', label: Text('Absent')),
                ],
                selected: {status},
                onSelectionChanged: (v) => setModal(() => status = v.first),
              ),
              const SizedBox(height: 12),
              if (status != 'absent')
                _infoRow('Auto Check-In Time', autoIn, highlight: true)
              else
                const Text(
                  'Absent save karne ke baad aaj ki attendance lock ho jayegi.',
                  style: TextStyle(fontSize: 12, color: AppColors.error),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: saving
                  ? null
                  : () async {
                      setModal(() => saving = true);
                      final err = await widget.store.markAttendance(
                        employeeId: emp.id,
                        attDate: _dateKey,
                        status: status,
                        checkIn: status == 'absent' ? '' : autoIn,
                        checkOut: '',
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (err != null && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                      }
                    },
              icon: const Icon(Icons.login_rounded, size: 18),
              label: Text(saving ? 'Saving...' : (status == 'absent' ? 'Save Absent' : 'Save Check-In')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String val, {bool highlight = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: highlight ? AppColors.secondaryContainer : AppColors.surfaceLow,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
            Text(
              val,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: highlight ? AppColors.onSecondaryContainer : AppColors.onSurface,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final todayLogs = s.attendanceLogs.where((a) => a.attDate == _dateKey).toList();
    final logByEmp = {for (final a in todayLogs) a.employeeId: a};

    final presentCount = todayLogs.where((a) => a.status == 'present').length;
    final lateCount = todayLogs.where((a) => a.status == 'late').length;
    final absentCount = todayLogs.where((a) => a.status == 'absent').length;

    return Scaffold(
      appBar: AppBar(title: const Text('Attendance Today')),
      body: RefreshIndicator(
        onRefresh: s.refreshAll,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Daily Attendance', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                Text(
                  DateFormat('EEE, d MMM yyyy').format(_selectedDate),
                  style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _pill(Icons.check_circle_outline, 'Present ($presentCount)',
                      AppColors.successContainer, AppColors.onSuccessContainer),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _pill(Icons.schedule, 'Late ($lateCount)',
                      AppColors.warningContainer, AppColors.onWarningContainer),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _pill(Icons.cancel_outlined, 'Absent ($absentCount)',
                      AppColors.errorContainer, AppColors.onErrorContainer),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Employees (Tap to Check-In / Check-Out)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (s.employees.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: const Text(
                  'No employees added yet. Add staff in Settings.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.onSurfaceVariant),
                ),
              )
            else
              ...s.employees.map((emp) {
                final log = logByEmp[emp.id];
                final st = log?.status;
                final locked = _isLocked(log);
                final checkedInOnly = log != null && log.checkIn.isNotEmpty && !locked;

                final badgeBg = st == 'present'
                    ? AppColors.successContainer
                    : st == 'late'
                        ? AppColors.warningContainer
                        : st == 'absent'
                            ? AppColors.errorContainer
                            : AppColors.surfaceLow;
                final badgeFg = st == 'present'
                    ? AppColors.onSuccessContainer
                    : st == 'late'
                        ? AppColors.onWarningContainer
                        : st == 'absent'
                            ? AppColors.onErrorContainer
                            : AppColors.onSurfaceVariant;
                final avatarBg = st == 'present'
                    ? AppColors.success
                    : st == 'absent'
                        ? AppColors.error
                        : AppColors.primary;
                final subtitle = st == 'absent'
                    ? 'Absent · Locked'
                    : (log != null && log.checkIn.isNotEmpty)
                        ? 'In ${log.checkIn}${log.checkOut.isNotEmpty ? " • Out ${log.checkOut} (${_calcDuration(log.checkIn, log.checkOut)})" : " • Tap to Check-Out"}'
                        : 'Tap for Auto Check-In';

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.outlineVariant),
                  ),
                  child: ListTile(
                    onTap: () => _handleEmployeeTap(emp, log),
                    leading: CircleAvatar(
                      backgroundColor: avatarBg,
                      child: Text(
                        _initials(emp.name),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                    title: Row(
                      children: [
                        Flexible(
                          child: Text(emp.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(20)),
                          child: Text(
                            st != null ? '${st[0].toUpperCase()}${st.substring(1)}' : 'Unmarked',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: badgeFg),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                    trailing: locked
                        ? const Icon(Icons.lock_rounded, color: AppColors.onSurfaceVariant)
                        : checkedInOnly
                            ? Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text('Out', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                              )
                            : const Icon(Icons.login_rounded, color: AppColors.primary),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _pill(IconData icon, String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
              ),
            ),
          ],
        ),
      );
}
