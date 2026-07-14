import 'package:flutter/material.dart';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';
import '../theme/app_colors.dart';
import '../services/food_logs_service.dart';
import '../services/health_service.dart';
import '../services/weight_service.dart';
import '../services/notification_service.dart';
import 'challenge_bottom_sheet.dart';
import '../services/challenge_service.dart';
import 'notification_test_bottom_sheet.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  DashboardScreenState createState() => DashboardScreenState();
}

class DashboardScreenState extends State<DashboardScreen> {
  final ChallengeService _challengeService = ChallengeService();
  DateTime _selectedDate = DateTime.now();
  int _targetCalories = 1463;
  List<FoodLogEntry> _todayLogs = [];
  double _todayTotalCalories = 0;
  double _todayProtein = 0;
  double _todayCarbs = 0;
  double _todayFat = 0;
  double _burnedCalories = 0;
  double _cumulativeDeficitWeightLoss = 0;
  final FoodLogsService _logsService = FoodLogsService();
  final HealthService _healthService = HealthService();
  double _userWeight = 70.0; // Mặc định
  Map<int, double> _weekProgress = {};

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    await _loadUserProfile();
    await _loadLogs();
    await _calculateCumulativeDeficit();
    // Tự động check-in hàng ngày
    await _challengeService.checkIn();
  }

  Future<void> _calculateCumulativeDeficit() async {
    final weightService = WeightService();
    final history = await weightService.getWeightHistory();
    
    DateTime today = DateTime.now();
    DateTime startDate;

    if (history.isEmpty) {
      // Nếu chưa có lịch sử, mặc định tính từ hôm nay
      startDate = today;
    } else {
      startDate = history.first.date;
    }
    
    int dayCount = today.difference(startDate).inDays + 1;
    if (dayCount <= 0) dayCount = 1;
    
    double totalDeficit = 0;
    // Tính toán nhanh hơn: Chỉ lấy 30 ngày gần nhất
    int daysToProcess = dayCount > 30 ? 30 : dayCount;

    final prefs = await SharedPreferences.getInstance();

    for (int i = 0; i < daysToProcess; i++) {
      DateTime date = today.subtract(Duration(days: i));
      String dateKey = "deficit_cache_${date.year}_${date.month}_${date.day}";
      DateTime todayNoon = DateTime(today.year, today.month, today.day);
      DateTime dateNoon = DateTime(date.year, date.month, date.day);

      double deficit = 0;
      if (dateNoon.isBefore(todayNoon) && prefs.containsKey(dateKey)) {
        deficit = prefs.getDouble(dateKey) ?? 0;
      } else {
        final logs = await _logsService.getLogsByDate(date);
        final health = await _healthService.getHealthDataByDate(date);
        
        double intake = logs.fold(0.0, (sum, item) => sum + item.calories);
        double burned = health.calculateTotalBurned(_userWeight);
        
        deficit = (_targetCalories + burned) - intake;
        // Bỏ dòng "if (deficit < 0) deficit = 0;" để tính đúng nếu ăn lố

        if (dateNoon.isBefore(todayNoon)) {
          await prefs.setDouble(dateKey, deficit);
        }
      }
      totalDeficit += deficit;
    }

    if (mounted) {
      final double manualOffset = prefs.getDouble('manual_weight_loss') ?? 0;
      setState(() {
        _cumulativeDeficitWeightLoss = (totalDeficit / 7700) + manualOffset;
      });
    }
  }

  Future<void> _loadLogs() async {
    final logs = await _logsService.getLogsByDate(_selectedDate);
    final healthData = await _healthService.getHealthDataByDate(_selectedDate);
    
    double totalCal = 0;
    double totalProtein = 0;
    double totalCarbs = 0;
    double totalFat = 0;

    for (var log in logs) {
      totalCal += log.calories;
      totalProtein += log.protein;
      totalCarbs += log.carbs;
      totalFat += log.fat;
    }

    // Tính toán tiến độ cho cả tuần
    int daysToSubtract = _selectedDate.weekday - 1;
    DateTime startOfWeek = _selectedDate.subtract(Duration(days: daysToSubtract));
    Map<int, double> weekProgress = {};
    for (int i = 0; i < 7; i++) {
      DateTime day = startOfWeek.add(Duration(days: i));
      if (day.isAfter(DateTime.now())) {
        weekProgress[i] = 0.0;
        continue;
      }
      final dayLogs = await _logsService.getLogsByDate(day);
      double dayCal = dayLogs.fold(0.0, (sum, item) => sum + item.calories);
      weekProgress[i] = _targetCalories > 0 ? (dayCal / _targetCalories).clamp(0.0, 1.0) : 0.0;
    }

    if (mounted) {
      setState(() {
        _todayLogs = logs;
        _todayTotalCalories = totalCal;
        _todayProtein = totalProtein;
        _todayCarbs = totalCarbs;
        _todayFat = totalFat;
        _weekProgress = weekProgress;
        // Sử dụng logic tính calo tiêu thụ dựa trên cân nặng thực tế
        _burnedCalories = healthData.calculateTotalBurned(_userWeight);
      });
    }
  }

  Future<void> _loadUserProfile() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? profileJson = prefs.getString('user_profile');
    if (profileJson != null) {
      UserProfile profile = UserProfile.fromJson(profileJson);
      if (mounted) {
        setState(() {
          _targetCalories = profile.dailyCalorieTarget;
          _userWeight = profile.currentWeight;
        });
      }
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      _loadLogs();
    }
  }

  void _showResetDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange),
            SizedBox(width: 8),
            Text("Reset toàn bộ?", style: TextStyle(fontSize: 18)),
          ],
        ),
        content: const Text(
          "Toàn bộ nhật ký ăn uống, cân nặng, dữ liệu sức khỏe và thông tin cá nhân sẽ bị xóa sạch. Bạn sẽ quay lại màn hình thiết lập ban đầu.\n\nHành động này không thể hoàn tác!",
          style: TextStyle(color: AppColors.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              try {
                // 1. Hủy toàn bộ thông báo đã đặt lịch
                await NotificationService().cancelAllNotifications();
              } catch (e) {
                print("Error cancelling notifications during reset: $e");
              }
              
              try {
                // 2. Xóa toàn bộ dữ liệu
                final prefs = await SharedPreferences.getInstance();
                await prefs.clear();
              } catch (e) {
                print("Error clearing preferences: $e");
              }

              if (mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil('/onboarding', (route) => false);
              }
            },
            child: const Text("Xóa sạch & Reset", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20.0, 10.0, 20.0, 90.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            _buildHeader(),
            const SizedBox(height: 20),
            _buildWeekCalendar(),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Hôm nay",
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                IconButton(
                  onPressed: _showResetDialog,
                  icon: const Icon(Icons.refresh, color: AppColors.textSecondary),
                  tooltip: "Reset dữ liệu",
                ),
              ],
            ),
            const SizedBox(height: 25),
            _buildMainSummaryCard(),
            const SizedBox(height: 15),
            // Thẻ Tổng thành quả tích lũy
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primaryGreen, AppColors.primaryGreen.withOpacity(0.8)],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: AppColors.primaryGreen.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.stars, color: Colors.white, size: 28),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("TỔNG THÀNH QUẢ KỶ LUẬT", style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(
                          "Bạn đã nỗ lực giảm được ${_cumulativeDeficitWeightLoss.toStringAsFixed(2)} kg",
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios, color: Colors.white54, size: 14),
                ],
              ),
            ),
            const SizedBox(height: 15),
            _buildMacroCards(),
            const SizedBox(height: 25),
            const Text(
              "Gần đây",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 10),
            _buildRecentFoodList(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final weekdays = ['Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7', 'Chủ Nhật'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        GestureDetector(
          onTap: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => const ChallengeBottomSheet(),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.pets, color: AppColors.textPrimary),
          ),
        ),
        GestureDetector(
          onTap: () => _selectDate(context),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    "Tháng ${_selectedDate.month} '${_selectedDate.year.toString().substring(2)}",
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down, size: 20),
                ],
              ),
              Text(
                weekdays[_selectedDate.weekday - 1],
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        // Góc phải: Nút test thông báo nhỏ gọn
        GestureDetector(
          onTap: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => const NotificationTestBottomSheet(),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primaryGreen.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.notifications_active_outlined,
                color: AppColors.primaryGreen, size: 22),
          ),
        ),
      ],
    );
  }

  Widget _buildWeekCalendar() {
    final days = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    
    // Calculate the start of the week (Monday)
    int daysToSubtract = _selectedDate.weekday - 1;
    DateTime startOfWeek = _selectedDate.subtract(Duration(days: daysToSubtract));

    final dates = List.generate(7, (i) => startOfWeek.add(Duration(days: i)).day.toString());

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (index) {
        bool isSelected = index == (_selectedDate.weekday - 1);
        DateTime dayDate = startOfWeek.add(Duration(days: index));
        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedDate = dayDate;
            });
            _loadLogs();
          },
          child: Column(
            children: [
              Text(
                days[index],
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primaryGreen : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 36,
                      height: 36,
                      child: CircularProgressIndicator(
                        value: _weekProgress[index] ?? 0.0,
                        backgroundColor: isSelected ? Colors.transparent : Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isSelected ? Colors.white.withOpacity(0.6) : AppColors.primaryGreen
                        ),
                        strokeWidth: 2.5,
                      ),
                    ),
                    Text(
                      dates[index],
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: isSelected ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildMainSummaryCard() {
    int consumed = _todayTotalCalories.toInt();
    int burned = _burnedCalories.toInt();
    int remaining = _targetCalories - consumed + burned;
    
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Calo Còn Lại", style: TextStyle(fontSize: 14, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        remaining < 0 ? "0" : remaining.toString(),
                        style: TextStyle(
                          fontSize: 36, 
                          fontWeight: FontWeight.bold, 
                          color: remaining < 0 ? AppColors.proteinRed : AppColors.textPrimary
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Text("kcal", style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                    ],
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    "${(consumed / _targetCalories * 100).toInt()}%",
                    style: const TextStyle(
                      fontWeight: FontWeight.w900, 
                      fontSize: 18, 
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: 75,
                    child: LinearProgressIndicator(
                      value: (consumed / _targetCalories).clamp(0.0, 1.0),
                      backgroundColor: Colors.grey.shade200,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        remaining < 0 ? AppColors.proteinRed : AppColors.primaryGreen,
                      ),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(color: AppColors.divider),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSummaryCol(Icons.emoji_events, "Mục tiêu", "$_targetCalories", AppColors.carbsYellow),
              _buildSummaryCol(Icons.restaurant, "Đã nạp", "$consumed", AppColors.textSecondary),
              _buildSummaryCol(Icons.local_fire_department, "Tiêu hao", "$burned", AppColors.proteinRed),
            ],
          ),
          // Thêm logic dự báo giảm cân
          if (remaining > 0) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primaryGreen.withOpacity(0.08),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.bolt, color: AppColors.primaryGreen, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "Thành quả tiêu hao: ${(remaining / 7.7).toStringAsFixed(1)} gram",
                      style: const TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryCol(IconData icon, String label, String value, Color iconColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: iconColor),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(width: 2),
            const Text(
              "kcal",
              style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
            ),
          ],
        )
      ],
    );
  }

  Widget _buildMacroCards() {
    int targetCarbs = (_targetCalories * 0.5 / 4).round();
    int targetProtein = (_targetCalories * 0.3 / 4).round();
    int targetFat = (_targetCalories * 0.2 / 9).round();

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildSingleMacroCard("Chất đạm", "${_todayProtein.toInt()}", "$targetProtein", AppColors.proteinRed, (targetProtein > 0 ? _todayProtein / targetProtein : 0.0).clamp(0.0, 1.0)),
        _buildSingleMacroCard("Tinh bột", "${_todayCarbs.toInt()}", "$targetCarbs", AppColors.carbsYellow, (targetCarbs > 0 ? _todayCarbs / targetCarbs : 0.0).clamp(0.0, 1.0)),
        _buildSingleMacroCard("Chất béo", "${_todayFat.toInt()}", "$targetFat", AppColors.fatGreen, (targetFat > 0 ? _todayFat / targetFat : 0.0).clamp(0.0, 1.0)),
      ],
    );
  }

  Widget _buildSingleMacroCard(String title, String current, String total, Color color, double progress) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 16,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  current,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                Text(
                  "/$total g",
                  style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentFoodList() {
    if (_todayLogs.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(30),
        alignment: Alignment.center,
        child: Column(
          children: [
            Icon(Icons.restaurant_menu, size: 50, color: Colors.grey.shade300),
            const SizedBox(height: 10),
            const Text("Hôm nay bạn chưa ăn gì", style: TextStyle(color: AppColors.textSecondary)),
          ],
        ),
      );
    }

    return Column(
      children: _todayLogs.reversed.map((log) => _buildFoodLogItem(log)).toList(),
    );
  }

  Widget _buildFoodLogItem(FoodLogEntry log) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 16, offset: const Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 55,
              height: 55,
              color: Colors.grey.shade200,
              child: log.imagePath.isNotEmpty
                  ? Image.file(
                      File(log.imagePath),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => const Icon(Icons.restaurant, color: AppColors.primaryGreen),
                    )
                  : const Icon(Icons.restaurant, color: AppColors.primaryGreen),
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log.name,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  "${log.calories.toInt()} kcal • ${log.timestamp.hour}:${log.timestamp.minute.toString().padLeft(2, '0')}",
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: AppColors.proteinRed, size: 20),
            onPressed: () async {
              // Hiển thị hộp thoại xác nhận xóa
              bool? confirm = await showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text("Xóa món ăn"),
                  content: Text("Bạn có chắc chắn muốn xóa '${log.name}' khỏi nhật ký?"),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Hủy")),
                    TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Xóa", style: TextStyle(color: AppColors.proteinRed))),
                  ],
                ),
              );

              if (confirm == true) {
                await _logsService.deleteLog(log.id);
                _loadLogs(); // Tải lại danh sách
              }
            },
          ),
        ],
      ),
    );
  }


}
