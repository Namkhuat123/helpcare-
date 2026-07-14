import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/food_item.dart';

class FoodLogEntry {
  final String id;
  final String name;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final String imagePath;
  final DateTime timestamp;

  FoodLogEntry({
    required this.id,
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.imagePath,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'calories': calories,
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
    'imagePath': imagePath,
    'timestamp': timestamp.toIso8601String(),
  };

  factory FoodLogEntry.fromJson(Map<String, dynamic> json) => FoodLogEntry(
    id: json['id'],
    name: json['name'],
    calories: (json['calories'] ?? 0).toDouble(),
    protein: (json['protein'] ?? 0).toDouble(),
    carbs: (json['carbs'] ?? 0).toDouble(),
    fat: (json['fat'] ?? 0).toDouble(),
    imagePath: json['imagePath'] ?? "",
    timestamp: DateTime.parse(json['timestamp']),
  );
}

class FoodLogsService {
  static const String _storageKey = 'food_logs_v1';

  // Lưu một món ăn mới vào nhật ký
  Future<void> saveFoodLog(FoodItem food, {DateTime? date}) async {
    final prefs = await SharedPreferences.getInstance();
    final String? logsJson = prefs.getString(_storageKey);
    List<FoodLogEntry> allLogs = [];
    
    if (logsJson != null) {
      final List<dynamic> decoded = jsonDecode(logsJson);
      allLogs = decoded.map((item) => FoodLogEntry.fromJson(item)).toList();
    }

    final targetDate = date ?? DateTime.now();
    
    final newEntry = FoodLogEntry(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: food.name,
      calories: food.totalNutrition.calories,
      protein: food.totalNutrition.protein,
      carbs: food.totalNutrition.carbs,
      fat: food.totalNutrition.fat,
      imagePath: food.imagePath,
      timestamp: targetDate,
    );

    allLogs.add(newEntry);
    await _saveLogs(allLogs, prefs);
  }

  // Lấy danh sách món ăn theo ngày cụ thể
  Future<List<FoodLogEntry>> getLogsByDate(DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    final String? logsJson = prefs.getString(_storageKey);
    if (logsJson == null) return [];

    final List<dynamic> decoded = jsonDecode(logsJson);
    final allLogs = decoded.map((item) => FoodLogEntry.fromJson(item)).toList();

    return allLogs.where((log) => 
      log.timestamp.year == date.year && 
      log.timestamp.month == date.month && 
      log.timestamp.day == date.day
    ).toList();
  }

  // Xóa một món ăn khỏi nhật ký
  Future<void> deleteLog(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final String? logsJson = prefs.getString(_storageKey);
    if (logsJson == null) return;

    final List<dynamic> decoded = jsonDecode(logsJson);
    final allLogs = decoded.map((item) => FoodLogEntry.fromJson(item)).toList();
    
    allLogs.removeWhere((log) => log.id == id);
    await _saveLogs(allLogs, prefs);
  }

  // Tính tổng calo theo ngày
  Future<double> getTotalCaloriesByDate(DateTime date) async {
    final logs = await getLogsByDate(date);
    return logs.fold<double>(0.0, (sum, item) => sum + item.calories);
  }

  Future<void> _saveLogs(List<FoodLogEntry> logs, SharedPreferences prefs) async {
    final String encoded = jsonEncode(logs.map((l) => l.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }
}
