import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class WeightLog {
  final double weight;
  final DateTime date;

  WeightLog({required this.weight, required this.date});

  Map<String, dynamic> toJson() => {
    'weight': weight,
    'date': date.toIso8601String(),
  };

  factory WeightLog.fromJson(Map<String, dynamic> json) => WeightLog(
    weight: (json['weight'] ?? 0).toDouble(),
    date: DateTime.parse(json['date']),
  );
}

class WeightService {
  static const String _storageKey = 'weight_history_v1';

  // Lưu một bản ghi cân nặng mới
  Future<void> saveWeight(double weight, {DateTime? date}) async {
    final prefs = await SharedPreferences.getInstance();
    List<WeightLog> history = await getWeightHistory();
    
    final newLog = WeightLog(
      weight: weight,
      date: date ?? DateTime.now(),
    );
    
    history.add(newLog);
    // Sắp xếp lịch sử theo ngày để biểu đồ không bị rối
    history.sort((a, b) => a.date.compareTo(b.date));
    
    final String encoded = jsonEncode(history.map((h) => h.toJson()).toList());
    await prefs.setString(_storageKey, encoded);

    // Cập nhật cân nặng hiện tại vào UserProfile luôn
    await _updateCurrentWeightInProfile(weight, prefs);
  }

  // Lấy toàn bộ lịch sử cân nặng
  Future<List<WeightLog>> getWeightHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonStr = prefs.getString(_storageKey);
    if (jsonStr == null) return [];

    final List<dynamic> decoded = jsonDecode(jsonStr);
    return decoded.map((item) => WeightLog.fromJson(item)).toList();
  }

  Future<void> _updateCurrentWeightInProfile(double weight, SharedPreferences prefs) async {
    String? profileJson = prefs.getString('user_profile');
    if (profileJson != null) {
      Map<String, dynamic> profile = jsonDecode(profileJson);
      profile['currentWeight'] = weight;
      await prefs.setString('user_profile', jsonEncode(profile));
    }
  }
}
