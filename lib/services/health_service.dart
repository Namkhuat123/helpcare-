import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class HealthData {
  final double waterCups; // Số ly nước (mỗi ly ~250ml)
  final int steps;
  final double activityCalories;
  final DateTime date;

  HealthData({
    required this.waterCups,
    required this.steps,
    required this.activityCalories,
    required this.date,
  });

  // Tính toán calo tiêu thụ dựa trên cân nặng (Mặc định 70kg nếu không có profile)
  double calculateTotalBurned(double userWeight) {
    // Công thức: Cân nặng * 0.0006 * số bước + Calo từ hoạt động khác
    double stepCalories = steps * userWeight * 0.0006;
    return activityCalories + stepCalories;
  }

  Map<String, dynamic> toJson() => {
    'waterCups': waterCups,
    'steps': steps,
    'activityCalories': activityCalories,
    'date': date.toIso8601String(),
  };

  factory HealthData.fromJson(Map<String, dynamic> json) => HealthData(
    waterCups: (json['waterCups'] ?? 0).toDouble(),
    steps: (json['steps'] ?? 0).toInt(),
    activityCalories: (json['activityCalories'] ?? 0).toDouble(),
    date: DateTime.parse(json['date']),
  );
}

class HealthService {
  static const String _storageKey = 'health_history_v1';

  // Lưu hoặc cập nhật dữ liệu sức khỏe theo ngày
  Future<void> updateHealthData({
    double? waterCups,
    int? steps,
    double? activityCalories,
    DateTime? date,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    List<HealthData> history = await getHealthHistory();
    
    final targetDate = date ?? DateTime.now();
    int existingIndex = history.indexWhere((h) => 
      h.date.year == targetDate.year && 
      h.date.month == targetDate.month && 
      h.date.day == targetDate.day
    );

    if (existingIndex != -1) {
      HealthData current = history[existingIndex];
      history[existingIndex] = HealthData(
        waterCups: waterCups ?? current.waterCups,
        steps: steps ?? current.steps,
        activityCalories: activityCalories ?? current.activityCalories,
        date: current.date,
      );
    } else {
      history.add(HealthData(
        waterCups: waterCups ?? 0,
        steps: steps ?? 0,
        activityCalories: activityCalories ?? 0,
        date: targetDate,
      ));
    }

    final String encoded = jsonEncode(history.map((h) => h.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  // Lấy dữ liệu sức khỏe của một ngày cụ thể
  Future<HealthData> getHealthDataByDate(DateTime date) async {
    List<HealthData> history = await getHealthHistory();
    try {
      return history.firstWhere((h) => 
        h.date.year == date.year && 
        h.date.month == date.month && 
        h.date.day == date.day
      );
    } catch (e) {
      return HealthData(waterCups: 0, steps: 0, activityCalories: 0, date: date);
    }
  }

  Future<List<HealthData>> getHealthHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonStr = prefs.getString(_storageKey);
    if (jsonStr == null) return [];

    final List<dynamic> decoded = jsonDecode(jsonStr);
    return decoded.map((item) => HealthData.fromJson(item)).toList();
  }
}
