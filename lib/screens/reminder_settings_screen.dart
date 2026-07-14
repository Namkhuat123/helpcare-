import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../services/notification_service.dart';

class ReminderSettingsScreen extends StatefulWidget {
  const ReminderSettingsScreen({super.key});

  @override
  State<ReminderSettingsScreen> createState() => _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState extends State<ReminderSettingsScreen> {
  final NotificationService _noti = NotificationService();

  Map<String, bool> _mealEnabled = {};
  Map<String, TimeOfDay> _mealTimes = {};
  bool _waterEnabled = true;
  int _waterInterval = 60;
  bool _isSaving = false;

  static const List<String> _mealKeys = ['breakfast', 'lunch', 'afternoon', 'dinner'];
  static const Map<String, String> _mealLabels = {
    'breakfast': 'Bữa sáng',
    'lunch': 'Bữa trưa',
    'afternoon': 'Bữa xế',
    'dinner': 'Bữa tối',
  };
  static const Map<String, IconData> _mealIcons = {
    'breakfast': Icons.wb_sunny,
    'lunch': Icons.wb_cloudy,
    'afternoon': Icons.cloud,
    'dinner': Icons.nights_stay,
  };
  static const Map<String, TimeOfDay> _defaultTimes = {
    'breakfast': const TimeOfDay(hour: 7, minute: 0),
    'lunch': const TimeOfDay(hour: 12, minute: 0),
    'afternoon': const TimeOfDay(hour: 15, minute: 30),
    'dinner': const TimeOfDay(hour: 19, minute: 0),
  };

  static const List<int> _waterIntervals = [15, 30, 45, 60, 90, 120, 180];
  static const Map<int, String> _waterLabels = {
    15: '15 phút',
    30: '30 phút',
    45: '45 phút',
    60: '1 giờ',
    90: '1.5 giờ',
    120: '2 giờ',
    180: '3 giờ',
  };

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      for (final key in _mealKeys) {
        _mealEnabled[key] = prefs.getBool('reminder_${key}_enabled') ?? false;
        final hour = prefs.getInt('reminder_${key}_hour') ?? _defaultTimes[key]!.hour;
        final minute = prefs.getInt('reminder_${key}_minute') ?? _defaultTimes[key]!.minute;
        _mealTimes[key] = TimeOfDay(hour: hour, minute: minute);
      }
      _waterEnabled = prefs.getBool('reminder_water_enabled') ?? true;
      _waterInterval = prefs.getInt('reminder_water_interval') ?? 60;
    });
  }

  Future<void> _pickTime(String key) async {
    final initial = _mealTimes[key] ?? _defaultTimes[key]!;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primaryGreen),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() => _mealTimes[key] = picked);
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);

    try {
      Map<String, int> hours = {};
      Map<String, int> minutes = {};
      for (final key in _mealKeys) {
        final time = _mealTimes[key] ?? _defaultTimes[key]!;
        hours[key] = time.hour;
        minutes[key] = time.minute;
      }

      await _noti.saveReminderSettings(
        mealEnabled: _mealEnabled,
        mealHours: hours,
        mealMinutes: minutes,
        waterEnabled: _waterEnabled,
        waterIntervalMinutes: _waterInterval,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Đã lưu cài đặt nhắc nhở!'),
            backgroundColor: AppColors.primaryGreen,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Cài đặt nhắc nhở'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 90),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader('Nhắc bữa ăn', Icons.restaurant),
            const SizedBox(height: 12),
            ..._mealKeys.map(_buildMealTile),
            const SizedBox(height: 16),
            _buildTestMealButtons(),
            const SizedBox(height: 30),
            _buildSectionHeader('Nhắc uống nước', Icons.water_drop),
            const SizedBox(height: 12),
            _buildWaterTile(),
            const SizedBox(height: 16),
            _buildTestWaterButton(),
            const SizedBox(height: 30),
            _buildDebugSection(),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 24, height: 24,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Text('Lưu cài đặt', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primaryGreen, size: 22),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildMealTile(String key) {
    final enabled = _mealEnabled[key] ?? false;
    final time = _mealTimes[key] ?? _defaultTimes[key]!;
    final label = _mealLabels[key] ?? key;
    final icon = _mealIcons[key] ?? Icons.restaurant;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: (enabled ? AppColors.primaryGreen : Colors.grey).withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: enabled ? AppColors.primaryGreen : Colors.grey, size: 22),
        ),
        title: Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
        subtitle: enabled
            ? Text('${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                style: const TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold))
            : const Text('Tắt', style: TextStyle(color: Colors.grey)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (enabled)
              GestureDetector(
                onTap: () => _pickTime(key),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryGreen.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.access_time, color: AppColors.primaryGreen, size: 20),
                ),
              ),
            const SizedBox(width: 8),
            Switch(
              value: enabled,
              onChanged: (val) => setState(() => _mealEnabled[key] = val),
              activeColor: AppColors.primaryGreen,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWaterTile() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (_waterEnabled ? Colors.blue : Colors.grey).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.water_drop, color: _waterEnabled ? Colors.blue : Colors.grey, size: 22),
            ),
            title: const Text('Nhắc uống nước', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            subtitle: _waterEnabled
                ? Text('Mỗi ${_waterLabels[_waterInterval] ?? "1 giờ"}',
                    style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold))
                : const Text('Tắt', style: TextStyle(color: Colors.grey)),
            trailing: Switch(
              value: _waterEnabled,
              onChanged: (val) => setState(() => _waterEnabled = val),
              activeColor: Colors.blue,
            ),
          ),
          if (_waterEnabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  const Text('Tần suất:', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _waterIntervals.map((interval) {
                          final selected = _waterInterval == interval;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: GestureDetector(
                              onTap: () => setState(() => _waterInterval = interval),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: selected ? Colors.blue : Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _waterLabels[interval] ?? '${interval}p',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                                    color: selected ? Colors.white : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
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

  Widget _buildTestMealButtons() {
    return Row(
      children: [
        Icon(Icons.science_outlined, color: AppColors.textSecondary, size: 16),
        const SizedBox(width: 6),
        const Text('Kiểm tra nhanh: ', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        const Spacer(),
        ..._mealKeys.map((key) {
          final label = _mealLabels[key] ?? key;
          final initial = label.substring(0, 1);
          return Padding(
            padding: const EdgeInsets.only(left: 4),
            child: GestureDetector(
              onTap: () => _testMealNotification(key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primaryGreen.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(initial, style: const TextStyle(color: AppColors.primaryGreen, fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildTestWaterButton() {
    return GestureDetector(
      onTap: _testWaterNotification,
      child: Row(
        children: [
          Icon(Icons.science_outlined, color: AppColors.textSecondary, size: 16),
          const SizedBox(width: 6),
          Text('Kiểm tra thông báo nước ngay', style: TextStyle(color: AppColors.textSecondary, fontSize: 13, decoration: TextDecoration.underline)),
        ],
      ),
    );
  }

  Future<void> _testMealNotification(String key) async {
    await _noti.showTestMealReminder(key);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã gửi thông báo thử "${_mealLabels[key]}"'),
          backgroundColor: AppColors.primaryGreen,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _testWaterNotification() async {
    await _noti.showTestWaterReminder();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã gửi thông báo thử uống nước'),
          backgroundColor: Colors.blue,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Widget _buildDebugSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.bug_report_outlined, color: Colors.orange.shade400, size: 18),
            const SizedBox(width: 8),
            Text('Chuẩn đoán lịch hẹn', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.orange.shade700)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _debugButton('Future 5s', Colors.red, () async {
                await _noti.testFutureDelayed();
                _showDebugSnack('Đã hẹn Future.delayed 5 giây');
              }),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _debugButton('Hẹn 2 ph', Colors.orange, () async {
                await _noti.scheduleDebugTest(minutes: 2);
                _showDebugSnack('Đã hẹn AlarmManager sau 2 phút');
              }),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _debugButton('Lặp daily', Colors.blue, () async {
                await _noti.scheduleDailyTest(delayMinutes: 1);
                _showDebugSnack('Đã hẹn lặp daily sau 1 phút');
              }),
            ),
          ],
        ),
      ],
    );
  }

  Widget _debugButton(String label, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13)),
      ),
    );
  }

  void _showDebugSnack(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.orange.shade700,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }
}