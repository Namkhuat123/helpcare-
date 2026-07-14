import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'notification_service.dart';

class ChallengeService {
  static const String _streakKey = 'current_streak';
  static const String _lastCheckInKey = 'last_check_in_date';
  static const String _badgesKey = 'earned_badges';

  final NotificationService _notificationService = NotificationService();

  // ============================================================
  // 1. CHECK-IN HÀNG NGÀY (Tự động gọi khi mở app)
  // ============================================================
  Future<void> checkIn() async {
    final prefs = await SharedPreferences.getInstance();

    int streak = prefs.getInt(_streakKey) ?? 0;
    String? lastCheckInStr = prefs.getString(_lastCheckInKey);

    DateTime now = DateTime.now();
    DateTime today = DateTime(now.year, now.month, now.day);

    if (lastCheckInStr != null) {
      DateTime lastCheckIn = DateTime.parse(lastCheckInStr);

      // Nếu đã check-in hôm nay rồi thì bỏ qua
      if (lastCheckIn.isAtSameMomentAs(today)) return;

      // Nếu check-in vào ngày hôm qua -> Tăng streak
      if (today.difference(lastCheckIn).inDays == 1) {
        streak++;
      } else {
        // Nếu đứt chuỗi -> Reset về 1
        streak = 1;
      }
    } else {
      // Lần check-in đầu tiên
      streak = 1;
    }

    await prefs.setInt(_streakKey, streak);
    await prefs.setString(_lastCheckInKey, today.toIso8601String());

    // Kiểm tra huy hiệu streak
    await _checkStreakBadges(streak);
  }

  // ============================================================
  // 2. THỬ THÁCH NHẬT KÝ ĂN (gọi khi có bữa ăn mới được log)
  // ============================================================

  /// Gọi mỗi khi có một bữa ăn được thêm vào nhật ký
  Future<void> checkFoodLogChallenges(int totalLogsToday, double totalCaloriesToday, int targetCalories) async {
    List<String> badges = await getEarnedBadges();
    final today = _todayKey();

    // --- HÀNG NGÀY: Ghi nhận bữa ăn đầu tiên ---
    final firstMealKey = 'first_meal_$today';
    final prefs = await SharedPreferences.getInstance();
    if (totalLogsToday >= 1 && !(prefs.getBool(firstMealKey) ?? false)) {
      await prefs.setBool(firstMealKey, true);
      if (!badges.contains('first_meal_ever')) {
        await _awardBadge('first_meal_ever');
        badges = await getEarnedBadges();
        await _notificationService.showChallengeComplete('🍽️ Bữa ăn đầu tiên trong app');
      }
    }

    // --- HÀNG NGÀY: Duy trì ghi nhận đủ 3 bữa trong ngày ---
    if (totalLogsToday >= 3 && !badges.contains('daily_3meals')) {
      await _awardBadge('daily_3meals');
      await _notificationService.showChallengeComplete('🥗 Ghi nhận 3 bữa trong ngày');
    }

    // --- HÀNG NGÀY: Cân bằng calo (ăn đủ 90%-110% target) ---
    final double lowerBound = targetCalories * 0.90;
    final double upperBound = targetCalories * 1.10;
    if (totalCaloriesToday >= lowerBound && totalCaloriesToday <= upperBound) {
      await _recordCalorieBalanceDay();
      if (!badges.contains('daily_calorie_balance')) {
        await _awardBadge('daily_calorie_balance');
        await _notificationService.showChallengeComplete('⚖️ Cân bằng calo hoàn hảo');
      }
      // Kiểm tra cân bằng calo 3 ngày liên tiếp (huy hiệu tuần)
      await _checkWeeklyCalorieBalance();
    }

    // --- HÀNG TUẦN: Ghi nhận bữa ăn 5 ngày/tuần ---
    await _checkWeeklyLogStreak();
  }

  // ============================================================
  // 3. THỬ THÁCH VẬN ĐỘNG (giữ nguyên từ trước)
  // ============================================================
  Future<void> checkDailyActivityChallenges(double waterCups, int steps, double activityCalories) async {
    List<String> badges = await getEarnedBadges();

    if (waterCups >= 8 && !badges.contains('daily_water_8')) {
      await _awardBadge('daily_water_8');
      await _notificationService.showChallengeComplete('💧 Thủy thần (8 ly nước)');
    }

    if (steps >= 10000 && !badges.contains('daily_steps_10k')) {
      await _awardBadge('daily_steps_10k');
      await _notificationService.showChallengeComplete('🏃 Chân chạy (10.000 bước)');
    }

    if (activityCalories >= 300 && !badges.contains('daily_burn_300')) {
      await _awardBadge('daily_burn_300');
      await _notificationService.showChallengeComplete('🏋️ Đốt mỡ (Tiêu hao 300 kcal)');
    }
  }

  // ============================================================
  // 4. KIỂM TRA HUY HIỆU STREAK NGÀY
  // ============================================================
  Future<void> _checkStreakBadges(int streak) async {
    List<String> badges = await getEarnedBadges();

    if (streak == 3 && !badges.contains('streak_3')) {
      await _awardBadge('streak_3');
      await _notificationService.showStreakNotification(3);
    } else if (streak == 7 && !badges.contains('streak_7')) {
      await _awardBadge('streak_7');
      await _notificationService.showStreakNotification(7);
    } else if (streak == 14 && !badges.contains('streak_14')) {
      await _awardBadge('streak_14');
      await _notificationService.showStreakNotification(14);
    } else if (streak == 30 && !badges.contains('streak_30')) {
      await _awardBadge('streak_30');
      await _notificationService.showStreakNotification(30);
    }
  }

  // ============================================================
  // 5. LOGIC TUẦN: Cân bằng calo 3 ngày liên tiếp
  // ============================================================
  Future<void> _recordCalorieBalanceDay() async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'calorie_balance_days';
    String? json = prefs.getString(key);
    List<String> days = json != null ? List<String>.from(jsonDecode(json)) : [];

    final today = _todayKey();
    if (!days.contains(today)) {
      days.add(today);
      // Chỉ giữ 14 ngày gần nhất
      if (days.length > 14) days = days.sublist(days.length - 14);
      await prefs.setString(key, jsonEncode(days));
    }
  }

  Future<void> _checkWeeklyCalorieBalance() async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'calorie_balance_days';
    String? json = prefs.getString(key);
    List<String> days = json != null ? List<String>.from(jsonDecode(json)) : [];

    // Kiểm tra 3 ngày liên tiếp gần nhất
    int consecutiveDays = 0;
    DateTime check = DateTime.now();
    for (int i = 0; i < 7; i++) {
      final dayKey = _keyForDate(check.subtract(Duration(days: i)));
      if (days.contains(dayKey)) {
        consecutiveDays++;
        if (consecutiveDays >= 3) break;
      } else {
        break;
      }
    }

    List<String> badges = await getEarnedBadges();
    if (consecutiveDays >= 3 && !badges.contains('weekly_calorie_balance_3days')) {
      await _awardBadge('weekly_calorie_balance_3days');
      await _notificationService.showChallengeComplete('📊 Cân bằng calo 3 ngày liên tiếp');
    }
  }

  // ============================================================
  // 6. LOGIC TUẦN: Ghi nhận bữa ăn 5 ngày trong 7 ngày qua
  // ============================================================
  Future<void> _checkWeeklyLogStreak() async {
    final prefs = await SharedPreferences.getInstance();
    int daysWithLogs = 0;
    final now = DateTime.now();
    for (int i = 0; i < 7; i++) {
      final day = now.subtract(Duration(days: i));
      final key = 'has_food_log_${_keyForDate(day)}';
      if (prefs.getBool(key) == true) daysWithLogs++;
    }

    // Ghi nhận hôm nay đã có log
    await prefs.setBool('has_food_log_${_todayKey()}', true);

    List<String> badges = await getEarnedBadges();
    if (daysWithLogs >= 5 && !badges.contains('weekly_log_5days')) {
      await _awardBadge('weekly_log_5days');
      await _notificationService.showChallengeComplete('📝 Ghi nhận 5 ngày trong tuần');
    }
    if (daysWithLogs >= 7 && !badges.contains('weekly_log_7days')) {
      await _awardBadge('weekly_log_7days');
      await _notificationService.showChallengeComplete('🌟 Ghi nhận trọn 7 ngày trong tuần');
    }
  }

  // ============================================================
  // 7. TIỆN ÍCH
  // ============================================================
  String _todayKey() {
    final now = DateTime.now();
    return _keyForDate(now);
  }

  String _keyForDate(DateTime date) {
    return '${date.year}_${date.month}_${date.day}';
  }

  Future<int> getCurrentStreak() async {
    final prefs = await SharedPreferences.getInstance();
    int streak = prefs.getInt(_streakKey) ?? 0;

    String? lastCheckInStr = prefs.getString(_lastCheckInKey);
    if (lastCheckInStr != null) {
      DateTime lastCheckIn = DateTime.parse(lastCheckInStr);
      DateTime today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
      if (today.difference(lastCheckIn).inDays > 1) streak = 0;
    }
    return streak;
  }

  Future<List<String>> getEarnedBadges() async {
    final prefs = await SharedPreferences.getInstance();
    String? badgesJson = prefs.getString(_badgesKey);
    if (badgesJson != null) {
      List<dynamic> decoded = jsonDecode(badgesJson);
      return decoded.cast<String>();
    }
    return [];
  }

  Future<void> _awardBadge(String badgeId) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> badges = await getEarnedBadges();
    if (!badges.contains(badgeId)) {
      badges.add(badgeId);
      await prefs.setString(_badgesKey, jsonEncode(badges));
    }
  }

  // ============================================================
  // 8. TEST UTILITIES
  // ============================================================
  Future<void> testResetBadges() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_badgesKey);
    await prefs.remove(_streakKey);
    await prefs.remove(_lastCheckInKey);
    await prefs.remove('calorie_balance_days');
    // Xóa các flag has_food_log của 14 ngày gần nhất
    final now = DateTime.now();
    for (int i = 0; i < 14; i++) {
      final day = now.subtract(Duration(days: i));
      await prefs.remove('has_food_log_${_keyForDate(day)}');
      await prefs.remove('first_meal_${_keyForDate(day)}');
    }
  }

  Future<void> testSimulateStreak(int days) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_streakKey, days - 1);

    DateTime yesterday = DateTime.now().subtract(const Duration(days: 1));
    DateTime yesterdayMidnight = DateTime(yesterday.year, yesterday.month, yesterday.day);
    await prefs.setString(_lastCheckInKey, yesterdayMidnight.toIso8601String());

    await prefs.setString(_badgesKey, jsonEncode([]));

    await checkIn();
  }
}
