import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';
import 'dart:convert';
import '../theme/app_colors.dart';
import '../models/user_profile.dart';
import '../services/weight_service.dart';
import '../services/food_logs_service.dart';
import '../services/health_service.dart';
import '../services/notification_service.dart';
import 'reminder_settings_screen.dart';

class WeightTrackingScreen extends StatefulWidget {
  const WeightTrackingScreen({super.key});

  @override
  State<WeightTrackingScreen> createState() => WeightTrackingScreenState();
}

class WeightTrackingScreenState extends State<WeightTrackingScreen> {
  int _selectedTab = 0; // 0: Tuần, 1: Tháng, 2: Năm
  double _currentWeight = 54.0;
  double _targetWeight = 50.0;
  String _unit = "kg";
  DateTime _currentViewDate = DateTime.now();
  final WeightService _weightService = WeightService();
  List<WeightLog> _history = [];
  double _manualWeightLoss = 0;
  double _cumulativeDeficitWeightLoss = 0;
  List<double> _dailyDeficits = []; // Lưu thâm hụt tích lũy theo ngày để vẽ biểu đồ

  void _changeDateRange(int delta) {
    setState(() {
      if (_selectedTab == 0) {
        _currentViewDate = _currentViewDate.add(Duration(days: delta * 7));
      } else if (_selectedTab == 1) {
        _currentViewDate = DateTime(_currentViewDate.year, _currentViewDate.month + delta, _currentViewDate.day);
      } else if (_selectedTab == 2) {
        _currentViewDate = DateTime(_currentViewDate.year + delta, _currentViewDate.month, _currentViewDate.day);
      }
    });
  }

  String _getDateRangeString() {
    if (_selectedTab == 0) {
      int daysToSubtract = _currentViewDate.weekday - 1;
      DateTime startOfWeek = _currentViewDate.subtract(Duration(days: daysToSubtract));
      DateTime endOfWeek = startOfWeek.add(const Duration(days: 6));
      return "${startOfWeek.day}/${startOfWeek.month} - ${endOfWeek.day}/${endOfWeek.month}/${endOfWeek.year}";
    } else if (_selectedTab == 1) {
      return "Tháng ${_currentViewDate.month}, ${_currentViewDate.year}";
    } else {
      return "Năm ${_currentViewDate.year}";
    }
  }

  List<FlSpot> _generateChartSpots(int count) {
    if (_history.isEmpty) {
      return [FlSpot(0, _currentWeight), FlSpot((count - 1).toDouble(), _currentWeight)];
    }

    List<FlSpot> spots = [];
    DateTime viewDate = _currentViewDate;
    
    for (int i = 0; i < count; i++) {
      DateTime pointDate;
      if (_selectedTab == 0) {
        int daysToSubtract = viewDate.weekday - 1;
        pointDate = viewDate.subtract(Duration(days: daysToSubtract - i));
      } else if (_selectedTab == 1) {
        pointDate = DateTime(viewDate.year, viewDate.month, i + 1);
      } else {
        pointDate = DateTime(viewDate.year, i + 1, 1);
      }

      // Tìm log gần nhất TRƯỚC HOẶC BẰNG ngày này
      WeightLog? lastKnownLog;
      for (var log in _history) {
        if (log.date.isBefore(pointDate.add(const Duration(days: 1)))) {
          if (lastKnownLog == null || log.date.isAfter(lastKnownLog.date)) {
            lastKnownLog = log;
          }
        }
      }
      
      double weightValue = lastKnownLog?.weight ?? _history.first.weight;
      
      // Nếu là điểm cuối cùng (Hôm nay), áp dụng số cân điều chỉnh
      if (i == count - 1) {
        // Thực tế hôm nay = Cân nặng cuối cùng - Số cân điều chỉnh (Manual Offset)
        // Lưu ý: _cumulativeDeficitWeightLoss đã được tính vào đường Kỷ luật, 
        // nên ở đây ta chỉ trừ Manual Adjustment để khớp với thẻ trạng thái.
        weightValue = weightValue - _manualWeightLoss;
      }

      spots.add(FlSpot(i.toDouble(), weightValue));
    }
    return spots;
  }

  List<FlSpot> _generateExpectedChartSpots() {
    int count = _selectedTab == 0 ? 7 : (_selectedTab == 1 ? 30 : 12);
    List<FlSpot> spots = [];
    double initialWeight = _history.isNotEmpty ? _history.first.weight : _currentWeight;
    DateTime startDate = _history.isNotEmpty ? _history.first.date : DateTime.now();
    DateTime viewDate = _currentViewDate;

    for (int i = 0; i < count; i++) {
      DateTime pointDate;
      if (_selectedTab == 0) {
        int daysToSubtract = viewDate.weekday - 1;
        pointDate = viewDate.subtract(Duration(days: daysToSubtract - i));
      } else if (_selectedTab == 1) {
        pointDate = DateTime(viewDate.year, viewDate.month, i + 1);
      } else {
        pointDate = DateTime(viewDate.year, i + 1, 1);
      }

      int daysSinceStart = pointDate.difference(DateTime(startDate.year, startDate.month, startDate.day)).inDays;
      
      double deficitKg = 0;
      if (daysSinceStart >= 0 && daysSinceStart < _dailyDeficits.length) {
        deficitKg = _dailyDeficits[daysSinceStart];
      } else if (daysSinceStart >= _dailyDeficits.length) {
        deficitKg = _cumulativeDeficitWeightLoss;
      }

      double progressFactor = (i + 1) / count;
      double manualOffsetProgress = _manualWeightLoss * progressFactor;
      
      spots.add(FlSpot(i.toDouble(), initialWeight - manualOffsetProgress - deficitKg));
    }
    return spots;
  }

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  void refresh() {
    _refreshData();
  }

  Future<void> _refreshData() async {
    await _loadUserProfile();
    await _loadHistory();
  }

  Future<void> _loadHistory() async {
    final history = await _weightService.getWeightHistory();
    SharedPreferences prefs = await SharedPreferences.getInstance();
    
    DateTime today = DateTime.now();
    DateTime startDate = history.isNotEmpty ? history.first.date : today;
    int dayCount = today.difference(startDate).inDays + 1;
    if (dayCount <= 0) dayCount = 1;

    final foodService = FoodLogsService();
    final healthService = HealthService();
    
    String? profileJson = prefs.getString('user_profile');
    double dailyGoal = 2000;
    if (profileJson != null) {
      final profile = UserProfile.fromJson(profileJson);
      dailyGoal = profile.dailyCalorieTarget.toDouble();
    }

    List<double> dailyDeficitHistory = [];
    double runningDeficit = 0;

    for (int i = 0; i < dayCount; i++) {
      DateTime date = startDate.add(Duration(days: i));
      String dateKey = "deficit_cache_${date.year}_${date.month}_${date.day}";
      DateTime todayNoon = DateTime(today.year, today.month, today.day);
      DateTime dateNoon = DateTime(date.year, date.month, date.day);
      
      double deficit = 0;
      
      // Nếu là ngày trong quá khứ và đã có cache, lấy từ cache để đảm bảo "bất biến"
      if (dateNoon.isBefore(todayNoon) && prefs.containsKey(dateKey)) {
        deficit = prefs.getDouble(dateKey) ?? 0;
      } else {
        // Tính toán mới
        final logs = await foodService.getLogsByDate(date);
        final health = await healthService.getHealthDataByDate(date);
        
        double intake = logs.fold(0.0, (sum, item) => sum + item.calories);
        double burned = health.activityCalories + (health.steps * 0.04);
        deficit = (dailyGoal + burned) - intake;
        if (deficit < 0) deficit = 0; // Không tính thâm hụt âm (ăn dư) vào thành quả kỷ luật
        
        // Nếu ngày đã qua, lưu vào cache để lần sau không bị tính lại theo mục tiêu mới
        if (dateNoon.isBefore(todayNoon)) {
          await prefs.setDouble(dateKey, deficit);
        }
      }
      runningDeficit += deficit;
      dailyDeficitHistory.add(runningDeficit / 7700);
    }

    if (mounted) {
      setState(() {
        _history = history;
        _dailyDeficits = dailyDeficitHistory;
        if (history.isNotEmpty) {
          _currentWeight = history.last.weight;
        }
        _manualWeightLoss = prefs.getDouble('manual_weight_loss') ?? 0;
        _cumulativeDeficitWeightLoss = runningDeficit / 7700;
      });
    }
  }

  Future<void> _saveManualWeightLoss(double val) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('manual_weight_loss', val);
    setState(() {
      _manualWeightLoss = val;
    });
  }

  Future<void> _loadUserProfile() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? profileJson = prefs.getString('user_profile');
    if (profileJson != null) {
      UserProfile profile = UserProfile.fromJson(profileJson);
      if (mounted) {
        setState(() {
          bool isMetric = profile.unitSystem == UnitSystem.metric;
          _unit = isMetric ? "kg" : "lbs";
          _currentWeight = isMetric ? profile.currentWeight : (profile.currentWeight / 0.453592);
          _targetWeight = isMetric ? profile.targetWeight : (profile.targetWeight / 0.453592);
        });
      }
    }
  }

  DateTime _logDate = DateTime.now();

  void _showUpdateWeightDialog() {
    final TextEditingController controller = TextEditingController(text: _currentWeight.toStringAsFixed(1));
    _logDate = DateTime.now(); // Reset về hôm nay mỗi khi mở dialog

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text("Cập nhật cân nặng"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: "Số cân nặng ($_unit)",
                  suffixText: _unit,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 15),
              InkWell(
                onTap: () async {
                  final DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: _logDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setDialogState(() {
                      _logDate = picked;
                    });
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today, size: 16, color: AppColors.primaryGreen),
                      const SizedBox(width: 10),
                      Text("Ngày cân: ${_logDate.day}/${_logDate.month}/${_logDate.year}"),
                    ],
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Hủy")),
            ElevatedButton(
              onPressed: () async {
                double? newW = double.tryParse(controller.text);
                if (newW != null) {
                  await _weightService.saveWeight(newW, date: _logDate);
                  Navigator.pop(context);
                  _refreshData();
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
              child: const Text("Lưu", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _showTargetWeightDialog() {
    final TextEditingController controller = TextEditingController(text: _targetWeight.toStringAsFixed(1));
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Sửa mục tiêu cân nặng"),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: "Cân nặng mục tiêu ($_unit)"),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Hủy")),
          ElevatedButton(
            onPressed: () async {
              double? newT = double.tryParse(controller.text);
              if (newT != null) {
                await _updateTargetInProfile(newT);
                Navigator.pop(context);
                _refreshData();
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
            child: const Text("Lưu", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _updateTargetInProfile(double weight) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? profileJson = prefs.getString('user_profile');
    if (profileJson != null) {
      UserProfile profile = UserProfile.fromJson(profileJson);
      UserProfile newProfile = UserProfile(
        gender: profile.gender,
        birthYear: profile.birthYear,
        unitSystem: profile.unitSystem,
        height: profile.height,
        currentWeight: profile.currentWeight,
        targetWeight: profile.unitSystem == UnitSystem.metric ? weight : weight * 0.453592,
        activityLevel: profile.activityLevel,
      );
      await prefs.setString('user_profile', newProfile.toJson());
    }
  }

  void _showActivityLevelDialog() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? profileJson = prefs.getString('user_profile');
    if (profileJson == null) return;
    
    UserProfile profile = UserProfile.fromJson(profileJson);
    ActivityLevel? selectedLevel = profile.activityLevel;

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text("Mức độ hoạt động"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: ActivityLevel.values.map((level) {
              String label = "";
              switch (level) {
                case ActivityLevel.sedentary: label = "Ít vận động (Văn phòng)"; break;
                case ActivityLevel.lightlyActive: label = "Vận động nhẹ (1-3 ngày/tuần)"; break;
                case ActivityLevel.moderatelyActive: label = "Vận động vừa (3-5 ngày/tuần)"; break;
                case ActivityLevel.veryActive: label = "Vận động mạnh (6-7 ngày/tuần)"; break;
                case ActivityLevel.extraActive: label = "Vận động cực độ (Lao động nặng)"; break;
              }
              return RadioListTile<ActivityLevel>(
                title: Text(label, style: const TextStyle(fontSize: 14)),
                value: level,
                groupValue: selectedLevel,
                onChanged: (val) {
                  setDialogState(() => selectedLevel = val);
                },
                activeColor: AppColors.primaryGreen,
                contentPadding: EdgeInsets.zero,
              );
            }).toList(),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Hủy")),
            ElevatedButton(
              onPressed: () async {
                if (selectedLevel != null) {
                  UserProfile newProfile = UserProfile(
                    gender: profile.gender,
                    birthYear: profile.birthYear,
                    unitSystem: profile.unitSystem,
                    height: profile.height,
                    currentWeight: profile.currentWeight,
                    targetWeight: profile.targetWeight,
                    activityLevel: selectedLevel!,
                  );
                  await prefs.setString('user_profile', newProfile.toJson());
                  Navigator.pop(context);
                  _refreshData();
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
              child: const Text("Cập nhật", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _showInitialWeightDialog() {
    // Hiển thị TỔNG số cân đang có (Tự động + Thủ công) để người dùng sửa trực tiếp trên tổng
    double currentTotal = _cumulativeDeficitWeightLoss + _manualWeightLoss;
    final TextEditingController controller = TextEditingController(text: currentTotal.toStringAsFixed(1));
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Chỉnh sửa Tổng số cân đã giảm"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Nhập tổng số cân nặng bạn muốn hiển thị ở mục 'Bạn đã giảm'."),
            const SizedBox(height: 15),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: "Tổng số cân đã giảm ($_unit)",
                prefixText: "- ",
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Hủy")),
          ElevatedButton(
            onPressed: () async {
              double? newTotal = double.tryParse(controller.text);
              if (newTotal != null) {
                // Tính toán phần bù mới: Phần bù = Tổng mong muốn - Phần calo tự động
                double newManualOffset = newTotal - _cumulativeDeficitWeightLoss;
                await _saveManualWeightLoss(newManualOffset);
                Navigator.pop(context);
                _refreshData();
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
            child: const Text("Lưu", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 15.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Cân nặng",
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                Row(
                  children: [
                    _buildReminderIcon(),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _showUpdateWeightDialog,
                      icon: const Icon(Icons.add, size: 18, color: Colors.white),
                      label: const Text("Cập nhật", style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        elevation: 0,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 25),
            _buildCurrentStatusCard(),
            _buildActivityLevelCard(),
            const SizedBox(height: 30),
            Text(
              "Tiến trình cân nặng ($_unit)",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 15),
            _buildTimeSegmentedControl(),
            const SizedBox(height: 20),
            _buildDateRangeSelector(),
            const SizedBox(height: 20),
            _buildChartArea(),
            const SizedBox(height: 30),
            const Text(
              "Lịch sử cân nặng",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 15),
            _buildHistoryList(),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildReminderIcon() {
    return GestureDetector(
      onTap: () async {
        final result = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => const ReminderSettingsScreen()),
        );
        if (result == true) {
          _refreshData();
        }
      },
      child: FutureBuilder<bool>(
        future: NotificationService().hasActiveReminders(),
        builder: (context, snapshot) {
          final hasActive = snapshot.data ?? true;
          return Stack(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryGreen.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.notifications_outlined,
                  color: hasActive ? AppColors.primaryGreen : Colors.grey,
                  size: 20,
                ),
              ),
              if (hasActive)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.orange,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHistoryList() {
    if (_history.isEmpty) {
      return const Center(child: Text("Chưa có dữ liệu lịch sử", style: TextStyle(color: AppColors.textSecondary)));
    }
    
    final sortedHistory = List<WeightLog>.from(_history).reversed.toList();

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sortedHistory.length,
      separatorBuilder: (context, index) => const Divider(color: AppColors.divider),
      itemBuilder: (context, index) {
        final log = sortedHistory[index];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text("${log.weight} $_unit", style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text("${log.date.day}/${log.date.month}/${log.date.year}"),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
            onPressed: () => _deleteHistoryItem(log),
          ),
        );
      },
    );
  }

  void _deleteHistoryItem(WeightLog log) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _history.remove(log);
    });
    final String encoded = jsonEncode(_history.map((h) => h.toJson()).toList());
    await prefs.setString('weight_history_v1', encoded);
    _refreshData();
  }


  Widget _buildCurrentStatusCard() {
    double initialWeight = _history.isNotEmpty ? _history.first.weight : _currentWeight;
    // Tổng số cân giảm = Thâm hụt Calo tự động + Số cân điều chỉnh thủ công
    double weightDiff = _cumulativeDeficitWeightLoss + _manualWeightLoss; 
    double totalGoalToLose = (initialWeight - _targetWeight).abs();
    double progressPercent = totalGoalToLose < 0.1 ? 0 : (weightDiff / totalGoalToLose).clamp(0.0, 1.0);
    bool isGaining = _targetWeight > initialWeight;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(isGaining ? "BẠN ĐÃ TĂNG" : "BẠN ĐÃ GIẢM", style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: _showInitialWeightDialog,
                          child: const Icon(Icons.edit, size: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          isGaining ? "+${weightDiff.abs().toStringAsFixed(1)}" : "-${weightDiff.abs().toStringAsFixed(1)}",
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.primaryGreen),
                        ),
                        Text(" $_unit", style: TextStyle(fontSize: 14, color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 40, color: AppColors.divider),
              const SizedBox(width: 20),
              Expanded(
                child: GestureDetector(
                  onTap: _showUpdateWeightDialog,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text("CÂN NẶNG HIỆN TẠI", style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                          const SizedBox(width: 4),
                          const Icon(Icons.edit, size: 12, color: AppColors.textSecondary),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(_currentWeight.toStringAsFixed(1), style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                          Text(" $_unit", style: TextStyle(fontSize: 14, color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("ĐÃ ĐẠT ĐƯỢC ${(progressPercent * 100).toInt()}% MỤC TIÊU", style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  Container(
                    height: 25,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: constraints.maxWidth * progressPercent,
                          decoration: BoxDecoration(
                            color: AppColors.primaryGreen,
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("${initialWeight.toStringAsFixed(1)} $_unit", style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      const Icon(Icons.arrow_forward, size: 14, color: AppColors.textSecondary),
                      GestureDetector(
                        onTap: _showTargetWeightDialog,
                        child: Row(
                          children: [
                            Text("${_targetWeight.toStringAsFixed(1)} $_unit", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryGreen)),
                            const SizedBox(width: 4),
                            const Icon(Icons.edit, size: 12, color: AppColors.primaryGreen),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              );
            }
          ),
        ],
      ),
    );
  }

  Widget _buildActivityLevelCard() {
    return GestureDetector(
      onTap: _showActivityLevelDialog,
      child: Container(
        margin: const EdgeInsets.only(top: 15),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5)),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.primaryGreen.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.bolt, color: AppColors.primaryGreen, size: 24),
            ),
            const SizedBox(width: 15),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("MỨC ĐỘ HOẠT ĐỘNG", style: TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                  SizedBox(height: 4),
                  Text("Tùy chỉnh cường độ vận động", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, color: AppColors.textSecondary, size: 14),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeSegmentedControl() {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          _buildTab("Tuần", 0),
          _buildTab("Tháng", 1),
          _buildTab("Năm", 2),
        ],
      ),
    );
  }

  Widget _buildTab(String title, int index) {
    bool isSelected = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedTab = index;
          });
        },
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryGreen : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            title,
            style: TextStyle(
              color: isSelected ? Colors.white : AppColors.textSecondary,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDateRangeSelector() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          icon: Icon(Icons.chevron_left, color: AppColors.textPrimary),
          onPressed: () => _changeDateRange(-1),
        ),
        SizedBox(
          width: 180,
          child: Text(
            _getDateRangeString(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)
          ),
        ),
        IconButton(
          icon: Icon(Icons.chevron_right, color: AppColors.textPrimary),
          onPressed: () => _changeDateRange(1),
        ),
      ],
    );
  }

  Widget _buildChartArea() {
    int pointsCount = _selectedTab == 0 ? 7 : (_selectedTab == 1 ? 30 : 12);
    double maxXVal = (pointsCount - 1).toDouble();
    double chartInterval = _selectedTab == 0 ? 1 : (_selectedTab == 1 ? 9 : 2);

    return SizedBox(
      height: 250,
      child: Column(
        children: [
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 1,
                  getDrawingHorizontalLine: (value) {
                    return FlLine(
                      color: AppColors.divider,
                      strokeWidth: 1,
                    );
                  },
                ),
                titlesData: FlTitlesData(
                  show: true,
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      interval: chartInterval,
                      getTitlesWidget: bottomTitleWidgets,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: leftTitleWidgets,
                      reservedSize: 32,
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: maxXVal,
                minY: [
                  _currentWeight,
                  _targetWeight,
                  (_history.isNotEmpty ? _history.first.weight : _currentWeight) - _manualWeightLoss,
                  _targetWeight - 5
                ].reduce(min) - 2,
                maxY: [
                  _currentWeight,
                  _targetWeight,
                  (_history.isNotEmpty ? _history.first.weight : _currentWeight),
                  _targetWeight + 5
                ].reduce(max) + 2,
                lineBarsData: [
                  // 1. Đường Mục tiêu (Grey Dash)
                  LineChartBarData(
                    spots: [
                      FlSpot(0, _targetWeight),
                      FlSpot(maxXVal, _targetWeight),
                    ],
                    isCurved: false,
                    color: Colors.grey.withOpacity(0.3),
                    dashArray: [5, 5],
                    dotData: const FlDotData(show: false),
                  ),
                  // 2. Đường TIẾN ĐỘ KỶ LUẬT (Orange Dash - Dựa trên Calo)
                  LineChartBarData(
                    spots: _generateExpectedChartSpots(),
                    isCurved: true,
                    color: Colors.orange.withOpacity(0.5),
                    barWidth: 2,
                    dashArray: [3, 3],
                    dotData: const FlDotData(show: false),
                  ),
                  // 3. Đường CÂN NẶNG THỰC TẾ (Green Solid)
                  LineChartBarData(
                    spots: _generateChartSpots(pointsCount),
                    isCurved: true,
                    color: AppColors.primaryGreen,
                    barWidth: 4,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primaryGreen.withOpacity(0.4),
                          AppColors.primaryGreen.withOpacity(0.0),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendItem(AppColors.primaryGreen, "Thực tế"),
              const SizedBox(width: 15),
              _buildLegendItem(Colors.orange.withOpacity(0.6), "Kỷ luật"),
              const SizedBox(width: 15),
              _buildLegendItem(Colors.grey.withOpacity(0.5), "Mục tiêu"),
            ],
          )
        ],
      ),
    );
  }

  Widget bottomTitleWidgets(double value, TitleMeta meta) {
    final style = TextStyle(fontSize: 10, color: AppColors.textSecondary);
    String text = '';
    
    if (_selectedTab == 0) { // Week
      final days = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
      if (value.toInt() >= 0 && value.toInt() < 7) {
        text = days[value.toInt()];
      }
    } else if (_selectedTab == 1) { // Month
      if (value == 0) text = '1';
      else if (value == 9) text = '10';
      else if (value == 18) text = '19';
      else if (value == 27) text = '28';
      else if (value == 29) text = '30';
    } else if (_selectedTab == 2) { // Year
      if (value.toInt() >= 0 && value.toInt() < 12) {
        text = 'T${value.toInt() + 1}';
      }
    }

    return SideTitleWidget(
      meta: meta,
      child: Text(text, style: style),
    );
  }

  Widget leftTitleWidgets(double value, TitleMeta meta) {
    final style = TextStyle(fontSize: 10, color: AppColors.textSecondary);
    return SideTitleWidget(
      meta: meta,
      child: Text(value.toInt().toString(), style: style, textAlign: TextAlign.right),
    );
  }

  Widget _buildLegendItem(Color color, String text) {
    return Row(
      children: [
        Container(width: 15, height: 2, color: color),
        const SizedBox(width: 5),
        Text(text, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ],
    );
  }
}
