import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../services/health_service.dart';
import '../services/challenge_service.dart';

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> with WidgetsBindingObserver {
  final HealthService _healthService = HealthService();
  DateTime _selectedDate = DateTime.now();
  double _waterCups = 0;
  int _steps = 0;
  double _activityCalories = 0;
  double _userWeight = 70.0;

  // Thử thách (Challenge)
  final ChallengeService _challengeService = ChallengeService();


  // Pedometer
  StreamSubscription<StepCount>? _stepCountSubscription;
  StreamSubscription<PedestrianStatus>? _pedestrianStatusSubscription;
  String _pedestrianStatus = 'Không rõ';
  bool _isToday = true;

  bool _pedometerAvailable = false;

  final int _stepTarget = 10000;
  final int _waterTarget = 8;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadHealthData();
    _initPedometer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stepCountSubscription?.cancel();
    _pedestrianStatusSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadHealthData();
    }
  }

  // --- PEDOMETER ---
  Future<void> _initPedometer() async {
    bool granted = await Permission.activityRecognition.isGranted;
    if (!granted) {
      granted = await Permission.activityRecognition.request() == PermissionStatus.granted;
    }

    if (granted) {
      try {
        _stepCountSubscription = Pedometer.stepCountStream.listen(
          _onStepCount,
          onError: _onStepError,
          cancelOnError: false,
        );
      } catch (e) {
        _onStepError(e);
      }
      
      try {
        _pedestrianStatusSubscription = Pedometer.pedestrianStatusStream.listen(
          _onPedestrianStatus,
          onError: _onStatusError,
          cancelOnError: false,
        );
      } catch (e) {
        _onStatusError(e);
      }
    } else {
      if (mounted) {
        setState(() {
          _pedestrianStatus = 'Thiếu quyền đếm bước';
          _pedometerAvailable = false;
        });
      }
    }
  }

  void _onStepCount(StepCount event) async {
    if (!mounted) return;

    // Lấy offset (bước chân lúc 0:00) từ prefs để tính bước trong ngày
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now();
    final todayKey = 'step_offset_${today.year}_${today.month}_${today.day}';

    int savedOffset = prefs.getInt(todayKey) ?? -1;
    if (savedOffset == -1) {
      // Lần đầu trong ngày → lưu offset
      await prefs.setInt(todayKey, event.steps);
      savedOffset = event.steps;
    }

    int stepsToday = event.steps - savedOffset;
    if (stepsToday < 0) stepsToday = 0;

    // Chỉ cập nhật nếu đang xem ngày hôm nay
    if (_isToday) {
      await _healthService.updateHealthData(steps: stepsToday, date: today);
      if (mounted) {
        setState(() {
          _steps = stepsToday;
          _pedometerAvailable = true;
        });
      }
    }
  }

  void _onStepError(dynamic error) {
    print("Pedometer error: $error");
    if (mounted) {
      setState(() {
        _pedometerAvailable = false;
        _pedestrianStatus = 'Máy không hỗ trợ';
      });
    }
  }

  void _onPedestrianStatus(PedestrianStatus event) {
    if (!mounted) return;
    setState(() {
      switch (event.status) {
        case 'walking':
          _pedestrianStatus = 'Đang đi bộ 🚶';
          break;
        case 'stopped':
          _pedestrianStatus = 'Đang đứng yên 🧍';
          break;
        default:
          _pedestrianStatus = 'Không rõ';
      }
    });
  }

  void _onStatusError(dynamic error) {
    print("Pedestrian status error: $error");
    if (mounted) setState(() => _pedestrianStatus = 'Máy không hỗ trợ');
  }

  // --- DATA LOADING ---
  Future<void> _loadHealthData() async {
    final data = await _healthService.getHealthDataByDate(_selectedDate);

    final prefs = await SharedPreferences.getInstance();
    final profileJson = prefs.getString('user_profile');
    double weight = 70.0;
    if (profileJson != null) {
      weight = (jsonDecode(profileJson)['currentWeight'] ?? 70.0).toDouble();
    }

    final now = DateTime.now();
    _isToday = _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;

    if (_isToday) {
      await _challengeService.checkIn();
      // Kiểm tra xem đã đạt thử thách hàng ngày chưa (nếu là hôm nay)
      await _challengeService.checkDailyActivityChallenges(data.waterCups, data.steps, data.activityCalories);
    }
    
    if (mounted) {
      setState(() {
        _waterCups = data.waterCups;
        _steps = data.steps;
        _activityCalories = data.activityCalories;
        _userWeight = weight;

      });
    }
  }

  void _changeDate(int days) {
    setState(() {
      _selectedDate = _selectedDate.add(Duration(days: days));
    });
    _loadHealthData();
  }

  // --- BUILD ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Sức khỏe",
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 5),
              const Text(
                "Theo dõi thói quen hàng ngày của bạn",
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              _buildDateSelector(),
              const SizedBox(height: 20),
              _buildWaterCard(),
              const SizedBox(height: 16),
              _buildStepsCard(),
              const SizedBox(height: 16),
              _buildActivityCard(),
            ],
          ),
        ),
      ),
    );
  }

  // --- WATER CARD ---
  Widget _buildWaterCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blue.shade400, Colors.blue.shade600],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(color: Colors.blue.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 5)),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Uống nước", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  Text("Mục tiêu: 8 ly (2L)", style: TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(15)),
                child: const Icon(Icons.water_drop, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 25),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildWaterBtn(Icons.remove, () {
                if (_waterCups > 0) _updateWater(_waterCups - 1);
              }),
              const SizedBox(width: 30),
              Column(
                children: [
                  Text(
                    _waterCups.toInt().toString(),
                    style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.bold),
                  ),
                  const Text("Ly đã uống", style: TextStyle(color: Colors.white70)),
                ],
              ),
              const SizedBox(width: 30),
              _buildWaterBtn(Icons.add, () => _updateWater(_waterCups + 1)),
            ],
          ),
          const SizedBox(height: 20),
          LinearProgressIndicator(
            value: (_waterCups / _waterTarget).clamp(0.0, 1.0),
            backgroundColor: Colors.white24,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }

  Widget _buildWaterBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: Icon(icon, color: Colors.blue),
      ),
    );
  }

  // --- STEPS CARD ---
  Widget _buildStepsCard() {
    final double kcalBurned = _steps * _userWeight * 0.0006;
    final double progress = (_steps / _stepTarget).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Bước chân", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
              // Trạng thái real-time (chỉ hiện khi đang xem ngày hôm nay)
              if (_isToday)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _pedestrianStatus.contains('đi') ? Colors.green.shade50 : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _pedometerAvailable ? _pedestrianStatus : 'Nhập tay',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _pedestrianStatus.contains('đi') ? Colors.green : AppColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _steps.toString(),
                style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 6, left: 6),
                child: Text("bước", style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
              ),
              const Spacer(),
              // Nút nhập tay (fallback khi pedometer không khả dụng hoặc ngày quá khứ)
              if (!_isToday || !_pedometerAvailable)
                TextButton.icon(
                  onPressed: _showStepsDialog,
                  icon: const Icon(Icons.edit, size: 14, color: AppColors.primaryGreen),
                  label: const Text("Nhập tay", style: TextStyle(color: AppColors.primaryGreen, fontSize: 13)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.local_fire_department, size: 14, color: Colors.orange.shade400),
              const SizedBox(width: 4),
              Text(
                "~${kcalBurned.toStringAsFixed(0)} kcal tiêu thụ",
                style: const TextStyle(color: AppColors.primaryGreen, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Text(
                "$_steps / $_stepTarget bước",
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(
                progress >= 1.0 ? AppColors.primaryGreen : Colors.orange.shade400,
              ),
              minHeight: 10,
            ),
          ),
          const SizedBox(height: 8),
          // Thông báo đạt mục tiêu
          if (_steps >= _stepTarget)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primaryGreen.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: AppColors.primaryGreen, size: 16),
                  SizedBox(width: 8),
                  Text("🎉 Đã đạt mục tiêu hôm nay! Xịn quá!", style: TextStyle(color: AppColors.primaryGreen, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // --- ACTIVITY CARD ---
  Widget _buildActivityCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.orange.shade400, Colors.red.shade400],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(color: Colors.orange.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Hoạt động thêm", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              Icon(Icons.local_fire_department, color: Colors.white),
            ],
          ),
          const SizedBox(height: 5),
          const Text("Tập gym, bơi lội, chạy bộ...", style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("${_activityCalories.toInt()}", style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.bold)),
                  const Text("kcal tiêu hao thêm", style: TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _showActivityDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white24,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.add, color: Colors.white, size: 16),
                label: const Text("Thêm", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- DATE SELECTOR ---
  Widget _buildDateSelector() {
    String dateStr = "${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}";
    final now = DateTime.now();
    if (_selectedDate.day == now.day && _selectedDate.month == now.month) {
      dateStr = "Hôm nay";
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _changeDate(-1)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(20)),
          child: Text(dateStr, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        ),
        IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => _changeDate(1)),
      ],
    );
  }

  // --- ACTIONS ---
  void _updateWater(double val) async {
    await _healthService.updateHealthData(waterCups: val, date: _selectedDate);
    _loadHealthData();
  }

  void _showStepsDialog() {
    final controller = TextEditingController(text: _steps.toString());
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Nhập bước chân thủ công"),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: "Tổng số bước", suffixText: "bước"),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Hủy")),
          ElevatedButton(
            onPressed: () async {
              int? s = int.tryParse(controller.text);
              if (s != null) {
                await _healthService.updateHealthData(steps: s, date: _selectedDate);
                Navigator.pop(context);
                _loadHealthData();
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
            child: const Text("Lưu", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showActivityDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Thêm Calo tiêu hao"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "Số Calo đã đốt", suffixText: "kcal"),
            ),
            const SizedBox(height: 12),
            const Text("Gợi ý nhanh:", style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final preset in [
                  ('Yoga 30p', 120),
                  ('Đạp xe 30p', 250),
                  ('Chạy bộ 5km', 350),
                  ('Bơi lội 30p', 300),
                  ('Gym 1h', 400),
                ])
                  ActionChip(
                    label: Text("${preset.$1} ~${preset.$2}"),
                    onPressed: () => controller.text = preset.$2.toString(),
                    backgroundColor: AppColors.primaryGreen.withOpacity(0.1),
                    labelStyle: const TextStyle(fontSize: 11, color: AppColors.primaryGreen),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Hủy")),
          ElevatedButton(
            onPressed: () async {
              double? c = double.tryParse(controller.text);
              if (c != null) {
                await _healthService.updateHealthData(
                  activityCalories: _activityCalories + c,
                  date: _selectedDate,
                );
                Navigator.pop(context);
                _loadHealthData();
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
            child: const Text("Lưu", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
