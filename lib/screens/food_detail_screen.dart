import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';
import '../theme/app_colors.dart';
import '../models/food_item.dart';
import '../services/food_logs_service.dart';
import '../services/health_service.dart';
import '../services/notification_service.dart';
import '../services/challenge_service.dart';
import 'dart:io';

class FoodDetailScreen extends StatefulWidget {
  final FoodItem? foodItem;
  final File? imageFile;

  const FoodDetailScreen({super.key, this.foodItem, this.imageFile});

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  late FoodItem _food;
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  double _userWeight = 70.0;

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _selectTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && picked != _selectedTime) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    // Use the passed food item (from AI) or load a default if null
    _food = widget.foodItem ?? _getFallbackFoodItem();
    _loadUserWeight();
  }

  Future<void> _loadUserWeight() async {
    final prefs = await SharedPreferences.getInstance();
    final profileJson = prefs.getString('user_profile');
    if (profileJson != null) {
      final profile = UserProfile.fromJson(profileJson);
      setState(() {
        _userWeight = profile.currentWeight;
      });
    }
  }

  FoodItem _getFallbackFoodItem() {
    return FoodItem(
      name: "Món ăn chưa xác định",
      healthScore: 5,
      totalQuantityGrams: 0,
      totalNutrition: Nutrition(calories: 0, protein: 0, carbs: 0, fat: 0),
      imagePath: widget.imageFile?.path ?? "",
      ingredients: [],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_horiz, color: AppColors.textPrimary),
            onPressed: () {},
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTitleArea(),
            const SizedBox(height: 25),
            const Text(
              "Calo & Dinh dưỡng",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 15),
            _buildSummaryGrid(),
            const SizedBox(height: 30),
            const SizedBox(height: 15),
            _buildIngredientsList(),
            const SizedBox(height: 30),
            // Nút Lưu Nhật Ký
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                onPressed: () async {
                  final logsService = FoodLogsService();
                  final notificationService = NotificationService();
                  
                  // Kết hợp ngày và giờ đã chọn
                  final DateTime finalTimestamp = DateTime(
                    _selectedDate.year,
                    _selectedDate.month,
                    _selectedDate.day,
                    _selectedTime.hour,
                    _selectedTime.minute,
                  );

                  // Lưu nhật ký
                  await logsService.saveFoodLog(_food, date: finalTimestamp);

                  // --- KIỂM TRA CALO VÀ BẮN THÔNG BÁO ---
                  final prefs = await SharedPreferences.getInstance();
                  int targetCalories = 1463; // Mặc định
                  final profileJson = prefs.getString('user_profile');
                  if (profileJson != null) {
                    final profile = UserProfile.fromJson(profileJson);
                    targetCalories = profile.dailyCalorieTarget;
                  }

                  final allLogsToday = await logsService.getLogsByDate(_selectedDate);
                  final totalToday = allLogsToday.fold<double>(0, (s, l) => s + l.calories);
                  
                  // --- KIỂM TRA THỬ THÁCH ---
                  await ChallengeService().checkFoodLogChallenges(
                    allLogsToday.length,
                    totalToday,
                    targetCalories,
                  );

                  // Lấy calo tiêu hao thực tế
                  final healthData = await HealthService().getHealthDataByDate(_selectedDate);
                  final double burnedToday = healthData.calculateTotalBurned(_userWeight);
                  
                  // Calo thực tế sau khi trừ tiêu hao
                  final netCalories = totalToday - burnedToday;

                  if (netCalories > targetCalories) {
                    // 🚨 Quá calo thực tế -> Bắn cảnh báo
                    await notificationService.showOverCalorieAlert();
                  } else if (netCalories >= targetCalories * 0.9) {
                    // ⚠️ Gần đạt giới hạn (>90%) -> Troll nhẹ
                    await notificationService.showTrollReminder();
                  } else if (netCalories >= targetCalories * 0.5 && netCalories <= targetCalories * 0.8) {
                    // ✅ Đang ăn ổn (50-80%) -> Khen ngợi
                    await notificationService.showAchievement();
                  }
                  
                  if (mounted) {
                    final int over = (netCalories - targetCalories).toInt();
                    final String calorieMsg = netCalories > targetCalories
                        ? '⚠️ Net hôm nay đã lố ${over} kcal!'
                        : '✅ Net còn ${(targetCalories - netCalories).toInt()} kcal hôm nay';

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("Đã lưu! $calorieMsg"),
                        duration: const Duration(seconds: 3),
                        backgroundColor: totalToday > targetCalories
                            ? Colors.red.shade600
                            : AppColors.primaryGreen,
                        action: SnackBarAction(
                          label: "OK",
                          textColor: Colors.white,
                          onPressed: () {},
                        ),
                      ),
                    );
                    Navigator.pop(context);
                  }
                },
                child: const Text(
                  "Xác nhận ăn món này",
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: TextButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.add, color: AppColors.primaryGreen),
                label: const Text(
                  "Thêm thành phần mới",
                  style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPickerButton({required IconData icon, required String label, required String value, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Icon(icon, size: 14, color: AppColors.primaryGreen),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleArea() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildPickerButton(
                    icon: Icons.calendar_today,
                    label: "Ngày ăn",
                    value: "${_selectedDate.day}/${_selectedDate.month}",
                    onTap: () => _selectDate(context),
                  ),
                  const SizedBox(width: 12),
                  _buildPickerButton(
                    icon: Icons.access_time,
                    label: "Giờ ăn",
                    value: "${_selectedTime.hour.toString().padLeft(2, '0')}:${_selectedTime.minute.toString().padLeft(2, '0')}",
                    onTap: () => _selectTime(context),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                _food.name,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.textPrimary, height: 1.2),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.favorite, color: AppColors.proteinRed, size: 16),
                  const SizedBox(width: 5),
                  Text("Sức Khỏe: ${_food.healthScore}/10", style: const TextStyle(fontSize: 14, color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: Align(
            alignment: Alignment.centerRight,
            child: Container(
              height: 100,
              width: 100,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 5),
                  ),
                ],
                border: Border.all(color: Colors.white, width: 3),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _food.imagePath.startsWith('http')
                    ? Image.network(_food.imagePath, fit: BoxFit.cover)
                    : Image.file(File(_food.imagePath), fit: BoxFit.cover),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryGrid() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildInfoCard(
                "Số lượng",
                "${_food.totalQuantityGrams.toInt()}",
                "g",
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: _buildInfoCard(
                "Calo",
                "${_food.totalNutrition.calories.toInt()}",
                "",
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        Row(
          children: [
            Expanded(
              child: _buildInfoCardWithIcon(
                "Chất đạm",
                "${_food.totalNutrition.protein.toInt()}",
                Icons.circle,
                AppColors.proteinRed,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildInfoCardWithIcon(
                "Tinh bột",
                "${_food.totalNutrition.carbs.toInt()}",
                Icons.eco,
                AppColors.carbsYellow,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildInfoCardWithIcon(
                "Chất béo",
                "${_food.totalNutrition.fat.toInt()}",
                Icons.water_drop,
                AppColors.fatGreen,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInfoCard(String title, String value, String unit) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 16, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          Text(title, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
              if (unit.isNotEmpty) Text(unit, style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCardWithIcon(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 16, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          Text(title, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
              const Text("g", style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIngredientsList() {
    return Column(
      children: _food.ingredients.map((ingredient) {
        return _buildIngredientItem(ingredient);
      }).toList(),
    );
  }

  Widget _buildIngredientItem(Ingredient ingredient) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ingredient.name,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text("${ingredient.quantityInGrams.toInt()}g • ", style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    Text("${ingredient.nutrition.calories.toInt()}kcal  ", style: const TextStyle(fontSize: 12, color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                    Icon(Icons.circle, size: 10, color: AppColors.proteinRed),
                    const SizedBox(width: 2),
                    Text("${ingredient.nutrition.protein.toInt()}", style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(width: 8),
                    Icon(Icons.eco, size: 10, color: AppColors.carbsYellow),
                    const SizedBox(width: 2),
                    Text("${ingredient.nutrition.carbs.toInt()}", style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(width: 8),
                    Icon(Icons.water_drop, size: 10, color: AppColors.fatGreen),
                    const SizedBox(width: 2),
                    Text("${ingredient.nutrition.fat.toInt()}", style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: 8),
                const Divider(color: AppColors.divider, height: 1),
              ],
            ),
          ),
          const SizedBox(width: 15),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.remove, size: 16, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
