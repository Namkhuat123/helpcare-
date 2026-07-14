import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import '../theme/app_colors.dart';
import '../models/user_profile.dart';
import '../services/notification_service.dart';
import '../services/weight_service.dart';
import 'main_navigation.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  // Form states
  Gender _gender = Gender.female;
  int _birthYear = 1995;
  UnitSystem _unitSystem = UnitSystem.metric;
  double _height = 165; // cm or inches depending on system
  double _currentWeight = 60; // kg or lbs
  double _targetWeight = 55; // kg or lbs
  ActivityLevel _activityLevel = ActivityLevel.lightlyActive;

  void _nextPage() {
    if (_currentPage < 3) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _finishOnboarding();
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _finishOnboarding() async {
    // Convert to metric internally if user used imperial
    double internalHeight = _unitSystem == UnitSystem.metric ? _height : _height * 2.54;
    double internalCurrentWeight = _unitSystem == UnitSystem.metric ? _currentWeight : _currentWeight * 0.453592;
    double internalTargetWeight = _unitSystem == UnitSystem.metric ? _targetWeight : _targetWeight * 0.453592;

    UserProfile profile = UserProfile(
      gender: _gender,
      birthYear: _birthYear,
      unitSystem: _unitSystem,
      height: internalHeight,
      currentWeight: internalCurrentWeight,
      targetWeight: internalTargetWeight,
      activityLevel: _activityLevel,
    );

    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_profile', profile.toJson());
    await prefs.setBool('onboarding_complete', true);
    
    // Lưu bản ghi cân nặng khởi đầu vào lịch sử
    final weightService = WeightService();
    await weightService.saveWeight(internalCurrentWeight, date: DateTime.now());

    // Xin quyền thông báo và đặt lịch nhắc nhở
    final notif = NotificationService();
    await notif.requestPermissions();
    
    // Xin quyền theo dõi vận động (bước chân)
    await Permission.activityRecognition.request();
    
    // Tải cài đặt nhắc nhở đã lưu (nếu có)
    await notif.loadAndApplyReminderSettings();

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const MainNavigation()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Progress Bar
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Row(
                children: [
                  if (_currentPage > 0)
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: _previousPage,
                    )
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: (_currentPage + 1) / 4,
                      backgroundColor: Colors.grey.shade200,
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryGreen),
                    ),
                  ),
                  const SizedBox(width: 48), // Balance spacing
                ],
              ),
            ),
            
            // Pages
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                children: [
                  _buildStep1(),
                  _buildStep2(),
                  _buildStep3(),
                  _buildStep4(),
                ],
              ),
            ),
            
            // Bottom Action
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: _nextPage,
                  child: Text(
                    _currentPage == 3 ? "Hoàn tất" : "Tiếp theo",
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Step 1: Gender and Age
  Widget _buildStep1() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.asset('assets/images/logo.jpg', width: 120, height: 120, fit: BoxFit.cover),
          ),
          const SizedBox(height: 20),
          const Text("Hãy cho chúng tôi biết về bạn", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
          const SizedBox(height: 40),
          const Text("Giới tính", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildSelectionButton("Nam", _gender == Gender.male, () => setState(() => _gender = Gender.male)),
              _buildSelectionButton("Nữ", _gender == Gender.female, () => setState(() => _gender = Gender.female)),
            ],
          ),
          const SizedBox(height: 30),
          const Text("Năm sinh", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(15)),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: _birthYear,
                isExpanded: true,
                menuMaxHeight: 300,
                items: List.generate(100, (index) => DateTime.now().year - index).map((year) {
                  return DropdownMenuItem<int>(
                    value: year,
                    child: Text(year.toString(), style: const TextStyle(fontSize: 18)),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _birthYear = val);
                },
              ),
            ),
          )
        ],
      ),
    );
  }

  // Step 2: Units
  Widget _buildStep2() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text("Hệ đơn vị bạn muốn dùng?", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
          const SizedBox(height: 10),
          const Text("Điều này giúp hiển thị số đo quen thuộc với bạn", style: TextStyle(color: AppColors.textSecondary), textAlign: TextAlign.center),
          const SizedBox(height: 40),
          _buildUnitOption("Hệ Metric", "Sử dụng cm cho chiều cao và kg cho cân nặng", UnitSystem.metric),
          const SizedBox(height: 15),
          _buildUnitOption("Hệ Imperial", "Sử dụng in cho chiều cao và lbs cho cân nặng", UnitSystem.imperial),
        ],
      ),
    );
  }

  Widget _buildUnitOption(String title, String subtitle, UnitSystem system) {
    bool isSelected = _unitSystem == system;
    return GestureDetector(
      onTap: () {
        setState(() {
          // Adjust defaults if switching systems
          if (_unitSystem != system) {
            if (system == UnitSystem.imperial) {
              _height = (_height / 2.54).roundToDouble();
              _currentWeight = (_currentWeight / 0.453592).roundToDouble();
              _targetWeight = (_targetWeight / 0.453592).roundToDouble();
            } else {
              _height = (_height * 2.54).roundToDouble();
              _currentWeight = (_currentWeight * 0.453592).roundToDouble();
              _targetWeight = (_targetWeight * 0.453592).roundToDouble();
            }
          }
          _unitSystem = system;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryGreen.withOpacity(0.1) : Colors.grey.shade100,
          border: Border.all(color: isSelected ? AppColors.primaryGreen : Colors.transparent, width: 2),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Icon(isSelected ? Icons.radio_button_checked : Icons.radio_button_off, color: isSelected ? AppColors.primaryGreen : Colors.grey),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isSelected ? AppColors.primaryGreen : AppColors.textPrimary)),
                  const SizedBox(height: 5),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  // Step 3: Body Metrics
  Widget _buildStep3() {
    String hUnit = _unitSystem == UnitSystem.metric ? "cm" : "in";
    String wUnit = _unitSystem == UnitSystem.metric ? "kg" : "lbs";

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text("Chỉ số cơ thể", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
          const SizedBox(height: 40),
          _buildNumberInput("Chiều cao ($hUnit)", _height, (v) => setState(() => _height = v)),
          const SizedBox(height: 20),
          _buildNumberInput("Cân nặng hiện tại ($wUnit)", _currentWeight, (v) => setState(() => _currentWeight = v)),
          const SizedBox(height: 20),
          _buildNumberInput("Mục tiêu cân nặng ($wUnit)", _targetWeight, (v) => setState(() => _targetWeight = v)),
        ],
      ),
    );
  }

  Widget _buildNumberInput(String label, double value, Function(double) onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.remove_circle_outline, color: AppColors.primaryGreen),
              onPressed: () => onChanged(value - 1),
            ),
            Expanded(
              child: Text(
                value.toStringAsFixed(1),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline, color: AppColors.primaryGreen),
              onPressed: () => onChanged(value + 1),
            ),
          ],
        )
      ],
    );
  }

  // Step 4: Activity Level
  Widget _buildStep4() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text("Mức độ vận động", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
          const SizedBox(height: 10),
          const Text("Điều này giúp tính toán chính xác lượng Calo bạn cần mỗi ngày", style: TextStyle(color: AppColors.textSecondary), textAlign: TextAlign.center),
          const SizedBox(height: 30),
          _buildActivityOption(ActivityLevel.sedentary, "Ít vận động", "Làm việc văn phòng, hầu như không tập thể dục"),
          _buildActivityOption(ActivityLevel.lightlyActive, "Vừa phải", "Tập thể dục nhẹ 1-3 ngày/tuần"),
          _buildActivityOption(ActivityLevel.moderatelyActive, "Năng động", "Tập thể dục 3-5 ngày/tuần"),
          _buildActivityOption(ActivityLevel.veryActive, "Rất năng động", "Tập thể dục nặng 6-7 ngày/tuần hoặc công việc chân tay"),
        ],
      ),
    );
  }

  Widget _buildActivityOption(ActivityLevel level, String title, String subtitle) {
    bool isSelected = _activityLevel == level;
    return GestureDetector(
      onTap: () => setState(() => _activityLevel = level),
      child: Container(
        margin: const EdgeInsets.only(bottom: 15),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryGreen.withOpacity(0.1) : Colors.grey.shade100,
          border: Border.all(color: isSelected ? AppColors.primaryGreen : Colors.transparent, width: 2),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isSelected ? AppColors.primaryGreen : AppColors.textPrimary)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionButton(String text, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 120,
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryGreen : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
